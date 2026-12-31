import CoreMotion
import Foundation

public enum PedometerError: Error, LocalizedError, Sendable {
    case unavailable
    case authorizationDenied
    case queryFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Le compteur de pas n'est pas disponible sur cet appareil."
        case .authorizationDenied:
            return "L'accès aux données de mouvement a été refusé. Autorisez Steps dans Réglages."
        case .queryFailed(let message):
            return "Impossible de lire les pas : \(message)"
        }
    }
}

public final class PedometerService: @unchecked Sendable {
    public static let shared = PedometerService()

    // Retained strongly on the singleton so ARC does not deallocate CMPedometer mid-query in WidgetKit.
    private let pedometer = CMPedometer()
    private let lock = NSLock()

    private init() {}

    public var isStepCountingAvailable: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return CMPedometer.isStepCountingAvailable()
        #endif
    }

    public var authorizationStatus: CMAuthorizationStatus {
        #if targetEnvironment(simulator)
        return .authorized
        #else
        return CMPedometer.authorizationStatus()
        #endif
    }

    public func queryDay(
        for dateKey: String,
        now: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) async throws -> StepDayRecord {
        #if targetEnvironment(simulator)
        let todayKey = DateKey.string(from: now, calendar: calendar)
        if dateKey == todayKey {
            return Self.makeSimulatedRecord(dateKey: dateKey, steps: simulatedTodaySteps, lastUpdated: now)
        }
        guard let start = DateKey.date(from: dateKey, calendar: calendar),
              let nextDay = calendar.date(byAdding: .day, value: 1, to: start),
              start < min(nextDay, now) else {
            return StepDayRecord(dateKey: dateKey, steps: 0, distanceMeters: 0, floorsAscended: 0, lastUpdated: now)
        }
        if let existing = SharedStepStore.shared.loadRecords()[dateKey] {
            return existing
        }
        return StepDayRecord(dateKey: dateKey, steps: 0, distanceMeters: 0, floorsAscended: 0, lastUpdated: now)
        #else
        guard isStepCountingAvailable else {
            throw PedometerError.unavailable
        }
        let status = authorizationStatus
        if status == .denied || status == .restricted {
            throw PedometerError.authorizationDenied
        }
        guard let start = DateKey.date(from: dateKey, calendar: calendar),
              let nextDay = calendar.date(byAdding: .day, value: 1, to: start) else {
            throw PedometerError.queryFailed("Date invalide : \(dateKey)")
        }
        let end = min(nextDay, now)
        guard start < end else {
            return StepDayRecord(dateKey: dateKey, steps: 0, distanceMeters: 0, floorsAscended: 0, lastUpdated: now)
        }

        let data = try await queryData(from: start, to: end)
        return StepDayRecord(
            dateKey: dateKey,
            steps: max(0, data.numberOfSteps.intValue),
            distanceMeters: max(0, data.distance?.doubleValue ?? 0),
            floorsAscended: max(0, data.floorsAscended?.intValue ?? 0),
            usedJoker: false,
            lastUpdated: now
        )
        #endif
    }

    public func queryToday(
        now: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) async throws -> StepDayRecord {
        let todayKey = DateKey.string(from: now, calendar: calendar)
        return try await queryDay(for: todayKey, now: now, calendar: calendar)
    }

    public func backfillLast7Days(
        now: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) async throws -> [StepDayRecord] {
        let todayKey = DateKey.string(from: now, calendar: calendar)
        var records: [StepDayRecord] = []
        records.reserveCapacity(7)
        for offset in -6...0 {
            let key = DateKey.addingDays(offset, to: todayKey, calendar: calendar)
            let record = try await queryDay(for: key, now: now, calendar: calendar)
            records.append(record)
        }
        return records
    }

    public func queryHourlySteps(
        for dateKey: String,
        now: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) async throws -> [HourlyStepBucket] {
        guard StepMetricsEngine.isWithinShortHistory(
            dateKey,
            referenceDate: now,
            calendar: calendar,
            days: SharedStepStore.hourlyCacheRetentionDays
        ) else {
            return []
        }

        let todayKey = DateKey.string(from: now, calendar: calendar)
        let maxHour = (dateKey == todayKey) ? calendar.component(.hour, from: now) : 23

        #if targetEnvironment(simulator)
        let targetSteps: Int
        if dateKey == todayKey {
            targetSteps = simulatedTodaySteps
        } else {
            targetSteps = SharedStepStore.shared.loadRecords()[dateKey]?.steps ?? 0
        }
        return Self.makeSimulatedHourlyBuckets(
            for: dateKey,
            targetSteps: max(0, targetSteps),
            maxHour: min(max(maxHour, 0), 23)
        )
        #else
        guard isStepCountingAvailable else {
            throw PedometerError.unavailable
        }
        let status = authorizationStatus
        if status == .denied || status == .restricted {
            throw PedometerError.authorizationDenied
        }
        guard let dayStart = DateKey.date(from: dateKey, calendar: calendar),
              let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
            throw PedometerError.queryFailed("Date invalide : \(dateKey)")
        }

        var buckets: [HourlyStepBucket] = []
        buckets.reserveCapacity(24)
        for hour in 0...23 {
            if hour > maxHour {
                buckets.append(HourlyStepBucket(hour: hour, steps: 0))
                continue
            }
            guard let hourStart = calendar.date(byAdding: .hour, value: hour, to: dayStart),
                  let nextHour = calendar.date(byAdding: .hour, value: hour + 1, to: dayStart) else {
                buckets.append(HourlyStepBucket(hour: hour, steps: 0))
                continue
            }
            let hourEnd = min(nextHour, min(nextDay, now))
            guard hourStart < hourEnd else {
                buckets.append(HourlyStepBucket(hour: hour, steps: 0))
                continue
            }
            let data = try await queryData(from: hourStart, to: hourEnd)
            buckets.append(HourlyStepBucket(hour: hour, steps: max(0, data.numberOfSteps.intValue)))
        }
        return buckets
        #endif
    }

    public func startLiveUpdates(
        from startOfDay: Date,
        onUpdate: @escaping @Sendable (StepDayRecord) -> Void
    ) {
        let dateKey = DateKey.string(from: startOfDay)
        #if targetEnvironment(simulator)
        onUpdate(Self.makeSimulatedRecord(dateKey: dateKey, steps: simulatedTodaySteps, lastUpdated: Date()))
        #else
        guard isStepCountingAvailable else { return }
        let status = authorizationStatus
        guard status != .denied && status != .restricted else { return }
        lock.lock()
        defer { lock.unlock() }
        pedometer.stopUpdates()
        pedometer.startUpdates(from: startOfDay) { data, error in
            guard error == nil, let data = data else { return }
            let record = StepDayRecord(
                dateKey: dateKey,
                steps: max(0, data.numberOfSteps.intValue),
                distanceMeters: max(0, data.distance?.doubleValue ?? 0),
                floorsAscended: max(0, data.floorsAscended?.intValue ?? 0),
                usedJoker: false,
                lastUpdated: Date()
            )
            onUpdate(record)
        }
        #endif
    }

    public func stopLiveUpdates() {
        #if !targetEnvironment(simulator)
        lock.lock()
        defer { lock.unlock() }
        pedometer.stopUpdates()
        #endif
    }

    #if !targetEnvironment(simulator)
    private func queryData(from start: Date, to end: Date) async throws -> CMPedometerData {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CMPedometerData, Error>) in
            let resumeGuard = ContinuationResumeGuard()
            self.pedometer.queryPedometerData(from: start, to: end) { data, error in
                guard resumeGuard.claim() else { return }
                if let error = error {
                    let nsError = error as NSError
                    if nsError.domain == CMErrorDomain,
                       nsError.code == Int(CMErrorMotionActivityNotAuthorized.rawValue)
                        || nsError.code == Int(CMErrorNotAuthorized.rawValue) {
                        continuation.resume(throwing: PedometerError.authorizationDenied)
                    } else {
                        continuation.resume(throwing: PedometerError.queryFailed(error.localizedDescription))
                    }
                    return
                }
                guard let data = data else {
                    continuation.resume(throwing: PedometerError.queryFailed("Aucune donnée renvoyée par le capteur."))
                    return
                }
                continuation.resume(returning: data)
            }
        }
    }
    #endif

    #if targetEnvironment(simulator)
    private static let simulatedTodayStepsKey = "steps.simulator.todaySteps"
    private static let defaultSimulatedTodaySteps = 7_600

    public var simulatedTodaySteps: Int {
        get {
            lock.lock()
            defer { lock.unlock() }
            let defaults = Self.simulatorDefaults()
            guard let stored = defaults.object(forKey: Self.simulatedTodayStepsKey) as? Int else {
                return Self.defaultSimulatedTodaySteps
            }
            return max(0, stored)
        }
        set {
            setSimulatedTodaySteps(newValue)
        }
    }

    public func setSimulatedTodaySteps(_ steps: Int) {
        lock.lock()
        defer { lock.unlock() }
        Self.simulatorDefaults().set(max(0, steps), forKey: Self.simulatedTodayStepsKey)
    }

    public func seedSimulatorHistoryIfNeeded(store: SharedStepStore = .shared, now: Date = Date()) {
        guard store.loadRecords().count < 2 else { return }
        let calendar = DateKey.isoCalendar
        let todayKey = DateKey.string(from: now, calendar: calendar)

        let historicalWeeks: [(offset: Int, values: [Int])] = [
            // Six weeks ago: Tue–Wed gold streak with Thu auto-joker bridging Wed–Fri.
            (-6, [10_320, 15_480, 15_640, 8_190, 10_760, 12_150, 10_490]),
            // Five weeks ago: Gold Tue, Thu auto-joker followed by Fri rest day, weekend rebound.
            (-5, [10_210, 15_280, 10_640, 6_450, 7_180, 10_360, 11_420]),
            // Four weeks ago: Gold Tue, Thu auto-joker bridging Wed–Fri, Sat–Sun gold streak wrapping into week -3.
            (-4, [12_480, 15_890, 10_540, 9_120, 10_680, 16_120, 15_340]),
            // Three weeks ago: Mon gold completes 3-day Sat–Mon wrap, Wed auto-joker, Gold Fri, Sat–Sun rest.
            (-3, [15_450, 11_210, 7_840, 10_830, 15_190, 6_920, 5_840])
        ]
        // Two weeks ago: Tue–Thu 3-day gold streak (15 420, 15 860, 16 250); Tue–Sun starts the active streak.
        let twoWeeksAgoValues = [9_840, 15_420, 15_860, 16_250, 10_880, 10_240, 10_620]
        // Previous week: sums to 67 060 (10 250/day avg excluding Sun auto-joker); Sun (5 560) uses 1 auto-joker to preserve the streak.
        let previousWeekValues = [10_180, 10_410, 10_260, 10_120, 10_340, 10_190, 5_560]
        // Current week past days (Mon–Sat): mirrors Chronographe V2 mockup values before today.
        let currentWeekValues = [10_420, 15_420, 8_250, 12_750, 10_380, 10_520]

        var records: [StepDayRecord] = []
        records.reserveCapacity(49)

        for week in historicalWeeks {
            let keys = DateKey.weekDayKeys(weekOffset: week.offset, referenceDate: now, calendar: calendar)
            for (index, key) in keys.enumerated() where index < week.values.count {
                records.append(Self.makeSimulatedRecord(dateKey: key, steps: week.values[index], lastUpdated: now))
            }
        }

        let twoWeeksAgoKeys = DateKey.weekDayKeys(weekOffset: -2, referenceDate: now, calendar: calendar)
        for (index, key) in twoWeeksAgoKeys.enumerated() where index < twoWeeksAgoValues.count {
            records.append(Self.makeSimulatedRecord(dateKey: key, steps: twoWeeksAgoValues[index], lastUpdated: now))
        }

        let previousWeekKeys = DateKey.weekDayKeys(weekOffset: -1, referenceDate: now, calendar: calendar)
        for (index, key) in previousWeekKeys.enumerated() where index < previousWeekValues.count {
            records.append(Self.makeSimulatedRecord(dateKey: key, steps: previousWeekValues[index], lastUpdated: now))
        }

        let currentWeekKeys = DateKey.weekDayKeys(weekOffset: 0, referenceDate: now, calendar: calendar)
        for (index, key) in currentWeekKeys.enumerated() where key < todayKey && index < currentWeekValues.count {
            records.append(Self.makeSimulatedRecord(dateKey: key, steps: currentWeekValues[index], lastUpdated: now))
        }

        records.append(Self.makeSimulatedRecord(dateKey: todayKey, steps: simulatedTodaySteps, lastUpdated: now))

        let merged = store.upsertRecords(records)
        let snapshot = StepMetricsEngine.buildSnapshot(
            records: merged,
            goals: store.loadGoals(),
            referenceDate: now,
            calendar: calendar
        )
        store.saveSnapshot(snapshot)
    }

    private static func simulatorDefaults() -> UserDefaults {
        if let groupID = SharedStepStore.resolvedAppGroupID(),
           let suite = UserDefaults(suiteName: groupID) {
            return suite
        }
        return .standard
    }

    private static func makeSimulatedRecord(dateKey: String, steps: Int, lastUpdated: Date) -> StepDayRecord {
        let clamped = max(0, steps)
        return StepDayRecord(
            dateKey: dateKey,
            steps: clamped,
            distanceMeters: Double(clamped) * 0.76,
            floorsAscended: clamped / 900,
            usedJoker: false,
            lastUpdated: lastUpdated
        )
    }

    private static let simulatorHourlyBaseWeights: [Double] = [
        0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        0.10, 0.30, 2.55, 0.22, 0.18, 0.22,
        1.75, 0.95, 0.18, 0.22, 0.30, 0.95,
        3.60, 0.85, 0.22, 0.10, 0.04, 0.0
    ]

    private static func makeSimulatedHourlyBuckets(
        for dateKey: String,
        targetSteps: Int,
        maxHour: Int
    ) -> [HourlyStepBucket] {
        guard targetSteps > 0 else {
            return (0..<24).map { HourlyStepBucket(hour: $0, steps: 0) }
        }

        let daySeed = deterministicHash(dateKey)
        let eveningPeakHour = 17 + Int(daySeed % 3)

        var weights = [Double](repeating: 0.0, count: 24)
        var totalWeight = 0.0
        for hour in 0...maxHour {
            var weight = simulatorHourlyBaseWeights[hour]
            if hour == eveningPeakHour {
                weight += 1.05
            }
            if weight > 0 {
                let hourSeed = deterministicHash("\(dateKey):\(hour)")
                let unit = Double(hourSeed % 1_001) / 1_000.0
                let jitter = 0.82 + 0.36 * unit
                weight *= jitter
                weights[hour] = weight
                totalWeight += weight
            }
        }

        guard totalWeight > 0 else {
            return (0..<24).map { hour in
                HourlyStepBucket(hour: hour, steps: hour == maxHour ? targetSteps : 0)
            }
        }

        var rawCounts = [Double](repeating: 0.0, count: 24)
        var floors = [Int](repeating: 0, count: 24)
        var allocated = 0
        for hour in 0...maxHour {
            let exact = Double(targetSteps) * (weights[hour] / totalWeight)
            rawCounts[hour] = exact
            let floored = Int(exact)
            floors[hour] = floored
            allocated += floored
        }

        let remainder = targetSteps - allocated
        if remainder > 0 {
            let rankedHours = (0...maxHour).sorted { lhs, rhs in
                let lhsFrac = rawCounts[lhs] - Double(floors[lhs])
                let rhsFrac = rawCounts[rhs] - Double(floors[rhs])
                if lhsFrac != rhsFrac {
                    return lhsFrac > rhsFrac
                }
                if weights[lhs] != weights[rhs] {
                    return weights[lhs] > weights[rhs]
                }
                return lhs < rhs
            }
            for index in 0..<remainder {
                floors[rankedHours[index % rankedHours.count]] += 1
            }
        }

        return (0..<24).map { hour in
            HourlyStepBucket(hour: hour, steps: floors[hour])
        }
    }

    private static func deterministicHash(_ value: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
    #endif
}

#if !targetEnvironment(simulator)
private final class ContinuationResumeGuard: @unchecked Sendable {
    private let lock = NSLock()
    private var hasResumed = false

    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !hasResumed else { return false }
        hasResumed = true
        return true
    }
}
#endif

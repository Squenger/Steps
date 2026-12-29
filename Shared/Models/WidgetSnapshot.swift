import Foundation

public enum WidgetActiveStreak: Equatable, Sendable {
    case none
    case standard(days: Int)
    case gold(days: Int)

    public var days: Int {
        switch self {
        case .none: return 0
        case .standard(let days), .gold(let days): return days
        }
    }

    public var isGold: Bool {
        if case .gold = self { return true }
        return false
    }

    public var labelText: String? {
        switch self {
        case .none:
            return nil
        case .standard(let days):
            return "Série : \(days) \(days > 1 ? "jours" : "jour")"
        case .gold(let days):
            return "Série dorée : \(days) \(days > 1 ? "jours" : "jour")"
        }
    }

    public var compactLabelText: String? {
        switch self {
        case .none:
            return nil
        case .standard(let days):
            return "Série \(days)j"
        case .gold(let days):
            return "Série dorée \(days)j"
        }
    }
}

public struct WidgetWeekDay: Codable, Identifiable, Equatable, Sendable {
    public var id: String { dateKey }
    public let dateKey: String
    public let shortLabel: String
    public let steps: Int
    public let tier: DailyTier
    public let usedJoker: Bool
    public let isToday: Bool
    public let isFuture: Bool
    public let barRatioToGold: Double

    public init(
        dateKey: String,
        shortLabel: String,
        steps: Int,
        tier: DailyTier,
        usedJoker: Bool,
        isToday: Bool,
        isFuture: Bool,
        barRatioToGold: Double
    ) {
        self.dateKey = dateKey
        self.shortLabel = shortLabel
        self.steps = steps
        self.tier = tier
        self.usedJoker = usedJoker
        self.isToday = isToday
        self.isFuture = isFuture
        self.barRatioToGold = barRatioToGold
    }
}

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var dateKey: String
    public var todaySteps: Int
    public var dailyGoal: Int
    public var goldGoal: Int
    public var weeklyAverageGoal: Int
    public var weeklyAverage: Int
    public var dailyStreak: Int
    public var weeklyStreak: Int
    public var jokersRemaining: Int
    public var usedJokerToday: Bool
    public var goldStreak: Int
    public var weekNumber: Int
    public var weekRangeLabel: String
    public var weekDays: [WidgetWeekDay]
    public var weeklyTotalSteps: Int
    public var weeklyDistanceMeters: Double
    public var weeklyGoldDaysCount: Int
    public var weeklyPreviousAverage: Int
    public var weeklyDeltaFromPrevious: Int
    public var lastUpdated: Date

    private enum CodingKeys: String, CodingKey {
        case dateKey
        case todaySteps
        case dailyGoal
        case goldGoal
        case weeklyAverageGoal
        case weeklyAverage
        case dailyStreak
        case weeklyStreak
        case jokersRemaining
        case usedJokerToday
        case goldStreak
        case weekNumber
        case weekRangeLabel
        case weekDays
        case weeklyTotalSteps
        case weeklyDistanceMeters
        case weeklyGoldDaysCount
        case weeklyPreviousAverage
        case weeklyDeltaFromPrevious
        case lastUpdated
    }

    public init(
        dateKey: String,
        todaySteps: Int,
        dailyGoal: Int,
        goldGoal: Int,
        weeklyAverageGoal: Int,
        weeklyAverage: Int,
        dailyStreak: Int,
        weeklyStreak: Int,
        jokersRemaining: Int,
        usedJokerToday: Bool,
        goldStreak: Int = 0,
        weekNumber: Int = 0,
        weekRangeLabel: String = "",
        weekDays: [WidgetWeekDay] = [],
        weeklyTotalSteps: Int = 0,
        weeklyDistanceMeters: Double = 0,
        weeklyGoldDaysCount: Int = 0,
        weeklyPreviousAverage: Int = 0,
        weeklyDeltaFromPrevious: Int = 0,
        lastUpdated: Date = Date()
    ) {
        self.dateKey = dateKey
        self.todaySteps = todaySteps
        self.dailyGoal = dailyGoal
        self.goldGoal = goldGoal
        self.weeklyAverageGoal = weeklyAverageGoal
        self.weeklyAverage = weeklyAverage
        self.dailyStreak = dailyStreak
        self.weeklyStreak = weeklyStreak
        self.jokersRemaining = jokersRemaining
        self.usedJokerToday = usedJokerToday
        self.goldStreak = goldStreak
        self.weekNumber = weekNumber
        self.weekRangeLabel = weekRangeLabel
        self.weekDays = weekDays
        self.weeklyTotalSteps = weeklyTotalSteps
        self.weeklyDistanceMeters = weeklyDistanceMeters
        self.weeklyGoldDaysCount = weeklyGoldDaysCount
        self.weeklyPreviousAverage = weeklyPreviousAverage
        self.weeklyDeltaFromPrevious = weeklyDeltaFromPrevious
        self.lastUpdated = lastUpdated
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.dateKey = try container.decode(String.self, forKey: .dateKey)
        self.todaySteps = try container.decode(Int.self, forKey: .todaySteps)
        self.dailyGoal = try container.decode(Int.self, forKey: .dailyGoal)
        self.goldGoal = try container.decode(Int.self, forKey: .goldGoal)
        self.weeklyAverageGoal = try container.decode(Int.self, forKey: .weeklyAverageGoal)
        self.weeklyAverage = try container.decode(Int.self, forKey: .weeklyAverage)
        self.dailyStreak = try container.decode(Int.self, forKey: .dailyStreak)
        self.weeklyStreak = try container.decode(Int.self, forKey: .weeklyStreak)
        self.jokersRemaining = try container.decode(Int.self, forKey: .jokersRemaining)
        self.usedJokerToday = try container.decode(Bool.self, forKey: .usedJokerToday)
        // Legacy v1.0–v1.2 snapshots do not include goldStreak.
        self.goldStreak = try container.decodeIfPresent(Int.self, forKey: .goldStreak) ?? 0
        // Legacy v1.0–v1.3 snapshots do not include weekly summary fields.
        self.weekNumber = try container.decodeIfPresent(Int.self, forKey: .weekNumber) ?? 0
        self.weekRangeLabel = try container.decodeIfPresent(String.self, forKey: .weekRangeLabel) ?? ""
        self.weekDays = try container.decodeIfPresent([WidgetWeekDay].self, forKey: .weekDays) ?? []
        self.weeklyTotalSteps = try container.decodeIfPresent(Int.self, forKey: .weeklyTotalSteps) ?? 0
        let rawDist = try container.decodeIfPresent(Double.self, forKey: .weeklyDistanceMeters) ?? 0
        self.weeklyDistanceMeters = rawDist.isFinite ? max(0, rawDist) : 0
        self.weeklyGoldDaysCount = try container.decodeIfPresent(Int.self, forKey: .weeklyGoldDaysCount) ?? 0
        self.weeklyPreviousAverage = try container.decodeIfPresent(Int.self, forKey: .weeklyPreviousAverage) ?? 0
        self.weeklyDeltaFromPrevious = try container.decodeIfPresent(Int.self, forKey: .weeklyDeltaFromPrevious) ?? 0
        self.lastUpdated = try container.decode(Date.self, forKey: .lastUpdated)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dateKey, forKey: .dateKey)
        try container.encode(todaySteps, forKey: .todaySteps)
        try container.encode(dailyGoal, forKey: .dailyGoal)
        try container.encode(goldGoal, forKey: .goldGoal)
        try container.encode(weeklyAverageGoal, forKey: .weeklyAverageGoal)
        try container.encode(weeklyAverage, forKey: .weeklyAverage)
        try container.encode(dailyStreak, forKey: .dailyStreak)
        try container.encode(weeklyStreak, forKey: .weeklyStreak)
        try container.encode(jokersRemaining, forKey: .jokersRemaining)
        try container.encode(usedJokerToday, forKey: .usedJokerToday)
        try container.encode(goldStreak, forKey: .goldStreak)
        try container.encode(weekNumber, forKey: .weekNumber)
        try container.encode(weekRangeLabel, forKey: .weekRangeLabel)
        try container.encode(weekDays, forKey: .weekDays)
        try container.encode(weeklyTotalSteps, forKey: .weeklyTotalSteps)
        try container.encode(weeklyDistanceMeters, forKey: .weeklyDistanceMeters)
        try container.encode(weeklyGoldDaysCount, forKey: .weeklyGoldDaysCount)
        try container.encode(weeklyPreviousAverage, forKey: .weeklyPreviousAverage)
        try container.encode(weeklyDeltaFromPrevious, forKey: .weeklyDeltaFromPrevious)
        try container.encode(lastUpdated, forKey: .lastUpdated)
    }

    public var activeStreak: WidgetActiveStreak {
        let safeDaily = max(0, dailyStreak)
        let safeGold = max(0, goldStreak)
        if safeGold >= 2 || (safeGold >= 1 && safeGold >= safeDaily) {
            return .gold(days: safeGold)
        }
        if safeDaily > 0 {
            return .standard(days: safeDaily)
        }
        return .none
    }

    public static var placeholder: WidgetSnapshot {
        let now = Date()
        let calendar = DateKey.isoCalendar
        let todayKey = DateKey.string(from: now, calendar: calendar)
        let goals = UserGoals(
            dailyGoal: 10_000,
            goldGoal: 15_000,
            weeklyAverageGoal: 10_000,
            weeklyJokerLimit: 1
        )
        let sampleSteps = [10_420, 15_420, 8_250, 12_750, 7_600, 10_380, 10_520]
        let dayKeys = DateKey.weekDayKeys(weekOffset: 0, referenceDate: now, calendar: calendar)

        var records: [String: StepDayRecord] = [:]
        var jokerAssigned = false
        for (index, key) in dayKeys.enumerated() {
            if key > todayKey {
                continue
            }
            let steps: Int
            let usedJoker: Bool
            if key == todayKey {
                steps = 7_600
                usedJoker = false
            } else {
                steps = index < sampleSteps.count ? sampleSteps[index] : 10_000
                if !jokerAssigned && steps < goals.dailyGoal {
                    usedJoker = true
                    jokerAssigned = true
                } else {
                    usedJoker = false
                }
            }
            records[key] = StepDayRecord(
                dateKey: key,
                steps: steps,
                distanceMeters: Double(steps) * 0.76,
                usedJoker: usedJoker,
                lastUpdated: now
            )
        }

        let previousKeys = DateKey.weekDayKeys(weekOffset: -1, referenceDate: now, calendar: calendar)
        for key in previousKeys {
            records[key] = StepDayRecord(
                dateKey: key,
                steps: 9_850,
                distanceMeters: Double(9_850) * 0.76,
                lastUpdated: now
            )
        }

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: goals,
            referenceDate: now,
            calendar: calendar
        )
        let widgetDays = summary.days.map { day in
            WidgetWeekDay(
                dateKey: day.dateKey,
                shortLabel: day.shortLabel,
                steps: day.steps,
                tier: day.tier,
                usedJoker: day.usedJoker,
                isToday: day.isToday,
                isFuture: day.isFuture,
                barRatioToGold: day.barRatioToGold
            )
        }

        return WidgetSnapshot(
            dateKey: todayKey,
            todaySteps: 7_600,
            dailyGoal: goals.dailyGoal,
            goldGoal: goals.goldGoal,
            weeklyAverageGoal: goals.weeklyAverageGoal,
            weeklyAverage: summary.dailyAverage,
            dailyStreak: 12,
            weeklyStreak: 2,
            jokersRemaining: 1,
            usedJokerToday: false,
            goldStreak: 0,
            weekNumber: summary.weekNumber,
            weekRangeLabel: summary.rangeLabel,
            weekDays: widgetDays,
            weeklyTotalSteps: summary.totalSteps,
            weeklyDistanceMeters: summary.totalDistanceMeters,
            weeklyGoldDaysCount: summary.goldDaysCount,
            weeklyPreviousAverage: summary.previousWeekAverage,
            weeklyDeltaFromPrevious: summary.deltaFromPreviousWeek,
            lastUpdated: now
        )
    }
}

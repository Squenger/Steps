import CoreMotion
import Foundation
import Observation
import UserNotifications
import WidgetKit

@MainActor
@Observable
public final class StepsViewModel {
    public var records: [String: StepDayRecord]
    public var goals: UserGoals
    public var notificationSettings: NotificationSettings
    public var todayRecord: StepDayRecord
    public var dailyProgress: DailyProgress
    public var streaks: StreakReport
    public var currentWeekSummary: WeekSummary
    public var selectedWeekOffset: Int
    public var selectedWeekSummary: WeekSummary
    public var selectedMonthOffset: Int
    public var selectedMonthCalendar: CalendarMonthSummary
    public var authorizationStatus: CMAuthorizationStatus
    public var isStepCountingAvailable: Bool
    public var isRefreshing: Bool
    public var lastSyncedAt: Date?
    public var activeAppGroupID: String?
    public var errorMessage: String?
    public var notificationAuthStatus: UNAuthorizationStatus
    public var todayHourlyBuckets: [HourlyStepBucket]
    public var isLoadingTodayHourly: Bool = false

    #if targetEnvironment(simulator)
    public var simulatedTodaySteps: Int
    #endif

    private let store: SharedStepStore
    private let pedometer: PedometerService
    private let scheduler: NotificationScheduler

    private var hourlyCacheByDateKey: [String: [HourlyStepBucket]] = [:]
    private var lastLiveStartDateKey: String?
    private var lastWidgetReloadSteps: Int?
    private var lastWidgetReloadTier: DailyTier?
    private var lastNotifEvalDate: Date?
    private var lastNotifEvalSteps: Int?
    private var lastNotifEvalTier: DailyTier?
    private var lastHourlyRefreshSteps: Int?

    public init(
        store: SharedStepStore = .shared,
        pedometer: PedometerService = .shared,
        scheduler: NotificationScheduler = .shared
    ) {
        self.store = store
        self.pedometer = pedometer
        self.scheduler = scheduler

        let now = Date()
        let todayKey = DateKey.string(from: now)
        let loadedRecords = store.loadRecords()
        let loadedGoals = store.loadGoals()
        let loadedSettings = store.loadNotificationSettings()
        let loadedToday = loadedRecords[todayKey] ?? StepDayRecord(dateKey: todayKey, steps: 0)
        let loadedTodayHourly = store.loadHourlySteps(for: todayKey) ?? []
        let initialProgress = StepMetricsEngine.dailyProgress(steps: loadedToday.steps, goals: loadedGoals)
        let initialStreaks = StreakCalculator.compute(records: loadedRecords, goals: loadedGoals, referenceDate: now)
        let initialWeek = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: loadedRecords,
            goals: loadedGoals,
            autoJokerKeys: initialStreaks.autoAppliedJokerDateKeys,
            referenceDate: now
        )
        let initialMonth = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: loadedRecords,
            goals: loadedGoals,
            referenceDate: now
        )

        self.records = loadedRecords
        self.goals = loadedGoals
        self.notificationSettings = loadedSettings
        self.todayRecord = loadedToday
        self.dailyProgress = initialProgress
        self.streaks = initialStreaks
        self.currentWeekSummary = initialWeek
        self.selectedWeekOffset = 0
        self.selectedWeekSummary = initialWeek
        self.selectedMonthOffset = 0
        self.selectedMonthCalendar = initialMonth
        self.authorizationStatus = pedometer.authorizationStatus
        self.isStepCountingAvailable = pedometer.isStepCountingAvailable
        self.isRefreshing = false
        self.lastSyncedAt = loadedToday.steps > 0 ? loadedToday.lastUpdated : nil
        self.activeAppGroupID = store.activeAppGroupID
        self.errorMessage = nil
        self.notificationAuthStatus = .notDetermined
        self.todayHourlyBuckets = loadedTodayHourly

        #if targetEnvironment(simulator)
        self.simulatedTodaySteps = pedometer.simulatedTodaySteps
        #endif

        if !loadedTodayHourly.isEmpty {
            self.hourlyCacheByDateKey[todayKey] = loadedTodayHourly
        }
    }

    public func onAppear() async {
        #if targetEnvironment(simulator)
        pedometer.seedSimulatorHistoryIfNeeded(store: store)
        simulatedTodaySteps = pedometer.simulatedTodaySteps
        #endif

        records = store.loadRecords()
        goals = store.loadGoals()
        notificationSettings = store.loadNotificationSettings()
        recomputeDerivedState(reloadWidget: false)

        startLiveUpdatesIfNeeded()
        await refreshNow()
        notificationAuthStatus = await scheduler.authorizationStatus()
        scheduler.scheduleNextBackgroundRefresh(settings: notificationSettings)
    }

    public func onSceneBecameActive() async {
        startLiveUpdatesIfNeeded()
        await refreshNow()
        notificationAuthStatus = await scheduler.authorizationStatus()
    }

    public func refreshNow() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        authorizationStatus = pedometer.authorizationStatus
        isStepCountingAvailable = pedometer.isStepCountingAvailable

        let now = Date()
        do {
            let fetched = try await pedometer.backfillLast7Days(now: now)
            records = store.upsertRecords(fetched)
            lastSyncedAt = now
            errorMessage = nil
            recomputeDerivedState(reloadWidget: true, referenceDate: now)
            await evaluateAndApplyNotifications(now: now)
            store.pruneHourlyCache(referenceDate: now)
            hourlyCacheByDateKey = hourlyCacheByDateKey.filter {
                StepMetricsEngine.isWithinShortHistory($0.key, referenceDate: now)
            }
            await loadTodayHourly(now: now)
        } catch let error as PedometerError {
            errorMessage = error.errorDescription
            recomputeDerivedState(reloadWidget: false, referenceDate: now)
        } catch {
            errorMessage = "Impossible d'actualiser les pas : \(error.localizedDescription)"
            recomputeDerivedState(reloadWidget: false, referenceDate: now)
        }

        authorizationStatus = pedometer.authorizationStatus
        isStepCountingAvailable = pedometer.isStepCountingAvailable
    }

    public func isHourlyAvailable(for dateKey: String, referenceDate: Date = Date()) -> Bool {
        StepMetricsEngine.isWithinShortHistory(dateKey, referenceDate: referenceDate)
    }

    public func loadTodayHourly(now: Date = Date()) async {
        let todayKey = DateKey.string(from: now)
        if todayHourlyBuckets.isEmpty,
           let cached = store.loadHourlySteps(for: todayKey),
           !cached.isEmpty {
            todayHourlyBuckets = cached
            hourlyCacheByDateKey[todayKey] = cached
        }

        isLoadingTodayHourly = true
        defer { isLoadingTodayHourly = false }

        do {
            let fetched = try await pedometer.queryHourlySteps(for: todayKey, now: now)
            if !fetched.isEmpty {
                todayHourlyBuckets = fetched
                hourlyCacheByDateKey[todayKey] = fetched
                store.saveHourlySteps(fetched, for: todayKey, referenceDate: now)
                lastHourlyRefreshSteps = todayRecord.steps
            }
        } catch {
            // Keep cached buckets silently.
        }
    }

    public func hourlySteps(for dateKey: String, now: Date = Date()) async -> [HourlyStepBucket] {
        guard StepMetricsEngine.isWithinShortHistory(dateKey, referenceDate: now) else {
            return []
        }

        let todayKey = DateKey.string(from: now)
        if dateKey != todayKey {
            if let memoryCached = hourlyCacheByDateKey[dateKey], !memoryCached.isEmpty {
                return memoryCached
            }
            if let diskCached = store.loadHourlySteps(for: dateKey), !diskCached.isEmpty {
                hourlyCacheByDateKey[dateKey] = diskCached
                return diskCached
            }
        }

        do {
            let fetched = try await pedometer.queryHourlySteps(for: dateKey, now: now)
            if !fetched.isEmpty {
                hourlyCacheByDateKey[dateKey] = fetched
                store.saveHourlySteps(fetched, for: dateKey, referenceDate: now)
                if dateKey == todayKey {
                    todayHourlyBuckets = fetched
                    lastHourlyRefreshSteps = todayRecord.steps
                }
                return fetched
            }
        } catch {
            // Fall back to cached buckets below.
        }

        if let memoryCached = hourlyCacheByDateKey[dateKey], !memoryCached.isEmpty {
            return memoryCached
        }
        if let diskCached = store.loadHourlySteps(for: dateKey), !diskCached.isEmpty {
            hourlyCacheByDateKey[dateKey] = diskCached
            return diskCached
        }
        return dateKey == todayKey ? todayHourlyBuckets : []
    }

    public func stopLiveUpdates() {
        pedometer.stopLiveUpdates()
        lastLiveStartDateKey = nil
    }

    public func toggleTodayJoker() {
        let now = Date()
        let todayKey = DateKey.string(from: now)
        let newValue = !todayRecord.usedJoker
        records = store.setJoker(for: todayKey, enabled: newValue)
        recomputeDerivedState(reloadWidget: true, referenceDate: now)
        Task { @MainActor [weak self] in
            await self?.evaluateAndApplyNotifications(now: Date())
        }
    }

    public func setSelectedWeekOffset(_ offset: Int) {
        let clamped = min(0, offset)
        selectedWeekOffset = clamped
        selectedWeekSummary = weekSummary(for: clamped)
    }

    public func weekSummary(for offset: Int) -> WeekSummary {
        StepMetricsEngine.weekSummary(
            weekOffset: min(0, offset),
            records: records,
            goals: goals,
            autoJokerKeys: streaks.autoAppliedJokerDateKeys,
            referenceDate: Date()
        )
    }

    public func setSelectedMonthOffset(_ offset: Int) {
        let clamped = min(0, offset)
        selectedMonthOffset = clamped
        selectedMonthCalendar = monthCalendar(for: clamped)
    }

    public func monthCalendar(for offset: Int) -> CalendarMonthSummary {
        CalendarMonthEngine.monthCalendar(
            monthOffset: min(0, offset),
            records: records,
            goals: goals,
            referenceDate: Date()
        )
    }

    public func updateGoals(_ newGoals: UserGoals) {
        let daily = max(100, newGoals.dailyGoal)
        let gold = max(daily + 500, newGoals.goldGoal)
        let weeklyAverage = max(100, newGoals.weeklyAverageGoal)
        let jokerLimit = max(0, newGoals.weeklyJokerLimit)
        let sanitized = UserGoals(
            dailyGoal: daily,
            goldGoal: gold,
            weeklyAverageGoal: weeklyAverage,
            weeklyJokerLimit: jokerLimit
        )

        goals = sanitized
        store.saveGoals(sanitized)
        recomputeDerivedState(reloadWidget: true)
        Task { @MainActor [weak self] in
            await self?.evaluateAndApplyNotifications(now: Date())
        }
    }

    public func updateNotificationSettings(_ newSettings: NotificationSettings) {
        notificationSettings = newSettings
        store.saveNotificationSettings(newSettings)
        scheduler.scheduleNextBackgroundRefresh(settings: newSettings)
        Task { @MainActor [weak self] in
            await self?.evaluateAndApplyNotifications(now: Date())
        }
    }

    public func addOrUpdateRule(_ rule: ConditionalReminderRule) {
        let trimmedTitle = rule.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let clampedThreshold: Int
        switch rule.thresholdKind {
        case .percentage:
            clampedThreshold = min(max(rule.thresholdValue, 1), 200)
        case .absoluteSteps:
            clampedThreshold = max(1, rule.thresholdValue)
        }
        let sanitized = ConditionalReminderRule(
            id: rule.id,
            title: trimmedTitle.isEmpty ? "Rappel" : trimmedTitle,
            hour: min(max(rule.hour, 0), 23),
            minute: min(max(rule.minute, 0), 59),
            thresholdKind: rule.thresholdKind,
            thresholdValue: clampedThreshold,
            isEnabled: rule.isEnabled
        )

        var updated = notificationSettings
        if let index = updated.customRules.firstIndex(where: { $0.id == sanitized.id }) {
            updated.customRules[index] = sanitized
        } else {
            updated.customRules.append(sanitized)
        }
        updateNotificationSettings(updated)
    }

    public func deleteRule(id: UUID) {
        var updated = notificationSettings
        updated.customRules.removeAll { $0.id == id }
        let todayKey = DateKey.string(from: Date())
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [NotificationEvaluator.ruleIdentifier(for: id, dateKey: todayKey)]
        )
        updateNotificationSettings(updated)
    }

    public func toggleRule(id: UUID, isEnabled: Bool) {
        var updated = notificationSettings
        guard let index = updated.customRules.firstIndex(where: { $0.id == id }) else { return }
        updated.customRules[index].isEnabled = isEnabled
        updateNotificationSettings(updated)
    }

    public func requestNotificationAuthorization() async {
        _ = await scheduler.requestAuthorization()
        notificationAuthStatus = await scheduler.authorizationStatus()
        await evaluateAndApplyNotifications(now: Date())
        scheduler.scheduleNextBackgroundRefresh(settings: notificationSettings)
    }

    public func sendTestNotification() async {
        let sent = await scheduler.sendTestNotification()
        notificationAuthStatus = await scheduler.authorizationStatus()
        if !sent && notificationAuthStatus == .denied {
            errorMessage = "Autorisez les notifications dans Réglages pour recevoir le test."
        }
    }

    #if targetEnvironment(simulator)
    public func applySimulatedSteps(_ steps: Int) {
        let clamped = max(0, steps)
        simulatedTodaySteps = clamped
        pedometer.setSimulatedTodaySteps(clamped)

        let now = Date()
        let todayKey = DateKey.string(from: now)
        let record = StepDayRecord(
            dateKey: todayKey,
            steps: clamped,
            distanceMeters: Double(clamped) * 0.76,
            floorsAscended: clamped / 900,
            usedJoker: records[todayKey]?.usedJoker ?? false,
            lastUpdated: now
        )
        records = store.upsertRecords([record])
        lastSyncedAt = now
        recomputeDerivedState(reloadWidget: true, referenceDate: now)
        Task { @MainActor [weak self] in
            await self?.evaluateAndApplyNotifications(now: now)
        }
        Task { @MainActor [weak self] in
            await self?.loadTodayHourly(now: Date())
        }
    }
    #endif

    private func startLiveUpdatesIfNeeded() {
        let now = Date()
        let todayKey = DateKey.string(from: now)
        guard lastLiveStartDateKey != todayKey else { return }
        lastLiveStartDateKey = todayKey
        pedometer.startLiveUpdates(from: DateKey.startOfDay(for: now)) { [weak self] record in
            Task { @MainActor [weak self] in
                self?.handleLiveRecord(record)
            }
        }
    }

    private func handleLiveRecord(_ record: StepDayRecord) {
        let now = Date()
        let todayKey = DateKey.string(from: now)
        // Restart live updates after midnight instead of writing stale day totals into today.
        guard record.dateKey == todayKey else {
            startLiveUpdatesIfNeeded()
            Task { @MainActor [weak self] in
                await self?.refreshNow()
            }
            return
        }

        records = store.upsertRecords([record])
        lastSyncedAt = now

        let newProgress = StepMetricsEngine.dailyProgress(steps: record.steps, goals: goals)
        let stepDelta = abs(record.steps - (lastWidgetReloadSteps ?? Int.min / 2))
        let tierChanged = newProgress.tier != lastWidgetReloadTier
        let shouldReloadWidget = lastWidgetReloadSteps == nil || stepDelta >= 25 || tierChanged

        recomputeDerivedState(reloadWidget: shouldReloadWidget, referenceDate: now)

        let notifStepDelta = abs(record.steps - (lastNotifEvalSteps ?? Int.min / 2))
        let notifTierChanged = newProgress.tier != lastNotifEvalTier
        let elapsed = lastNotifEvalDate.map { now.timeIntervalSince($0) } ?? .infinity
        if lastNotifEvalDate == nil || notifTierChanged || notifStepDelta >= 50 || elapsed >= 60 {
            Task { @MainActor [weak self] in
                await self?.evaluateAndApplyNotifications(now: now)
            }
        }

        let hourlyStepDelta = abs(record.steps - (lastHourlyRefreshSteps ?? Int.min / 2))
        if !isLoadingTodayHourly && (todayHourlyBuckets.isEmpty || hourlyStepDelta >= 50) {
            lastHourlyRefreshSteps = record.steps
            Task { @MainActor [weak self] in
                await self?.loadTodayHourly(now: now)
            }
        }
    }

    private func recomputeDerivedState(reloadWidget: Bool, referenceDate: Date = Date()) {
        let todayKey = DateKey.string(from: referenceDate)
        todayRecord = records[todayKey] ?? StepDayRecord(dateKey: todayKey, steps: 0)
        dailyProgress = StepMetricsEngine.dailyProgress(steps: todayRecord.steps, goals: goals)
        streaks = StreakCalculator.compute(records: records, goals: goals, referenceDate: referenceDate)
        currentWeekSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: goals,
            autoJokerKeys: streaks.autoAppliedJokerDateKeys,
            referenceDate: referenceDate
        )
        selectedWeekSummary = selectedWeekOffset == 0
            ? currentWeekSummary
            : StepMetricsEngine.weekSummary(
                weekOffset: selectedWeekOffset,
                records: records,
                goals: goals,
                autoJokerKeys: streaks.autoAppliedJokerDateKeys,
                referenceDate: referenceDate
            )
        selectedMonthCalendar = CalendarMonthEngine.monthCalendar(
            monthOffset: selectedMonthOffset,
            records: records,
            goals: goals,
            referenceDate: referenceDate
        )

        guard reloadWidget else { return }
        let snapshot = StepMetricsEngine.buildSnapshot(
            records: records,
            goals: goals,
            referenceDate: referenceDate
        )
        store.saveSnapshot(snapshot)
        lastWidgetReloadSteps = todayRecord.steps
        lastWidgetReloadTier = dailyProgress.tier
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func evaluateAndApplyNotifications(now: Date) async {
        let dateKey = DateKey.string(from: now)
        let alreadyNotified = store.notifiedMilestones(on: dateKey)
        let evaluation = NotificationEvaluator.evaluate(
            todaySteps: todayRecord.steps,
            dateKey: dateKey,
            now: now,
            goals: goals,
            streaks: streaks,
            settings: notificationSettings,
            alreadyNotifiedMilestones: alreadyNotified
        )
        lastNotifEvalDate = now
        lastNotifEvalSteps = todayRecord.steps
        lastNotifEvalTier = dailyProgress.tier
        await scheduler.apply(
            evaluation: evaluation,
            goals: goals,
            store: store,
            dateKey: dateKey
        )
    }
}

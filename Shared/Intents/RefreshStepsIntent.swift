import AppIntents
import Foundation
import UserNotifications
#if canImport(WidgetKit)
import WidgetKit
#endif

public struct RefreshStepsIntent: AppIntent {
    public static var title: LocalizedStringResource = "Actualiser les pas"
    public static var description = IntentDescription(
        "Synchronise immédiatement le compteur de pas depuis le capteur de l'iPhone et met à jour le widget."
    )
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let now = Date()
        let calendar = DateKey.isoCalendar
        let todayKey = DateKey.string(from: now, calendar: calendar)
        let yesterdayKey = DateKey.addingDays(-1, to: todayKey, calendar: calendar)
        let store = SharedStepStore.shared
        let pedometer = PedometerService.shared

        var records = store.loadRecords()
        var incoming: [StepDayRecord] = []

        do {
            // Query yesterday alongside today so midnight rollover preserves late-night steps.
            let yesterdayRecord = try await pedometer.queryDay(for: yesterdayKey, now: now, calendar: calendar)
            let todayRecord = try await pedometer.queryDay(for: todayKey, now: now, calendar: calendar)
            if yesterdayRecord.steps > 0 || records[yesterdayKey] != nil {
                incoming.append(yesterdayRecord)
            }
            incoming.append(todayRecord)
        } catch {
            // Fall back to stored records so tapping refresh on the widget never triggers an error alert.
        }

        if !incoming.isEmpty {
            records = store.upsertRecords(incoming)
        }

        let goals = store.loadGoals()
        let snapshot = StepMetricsEngine.buildSnapshot(
            records: records,
            goals: goals,
            referenceDate: now,
            calendar: calendar
        )
        store.saveSnapshot(snapshot)

        await updateNotifications(
            todaySteps: snapshot.todaySteps,
            dateKey: todayKey,
            now: now,
            goals: goals,
            records: records,
            store: store,
            calendar: calendar
        )

        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif

        return .result()
    }

    private func updateNotifications(
        todaySteps: Int,
        dateKey: String,
        now: Date,
        goals: UserGoals,
        records: [String: StepDayRecord],
        store: SharedStepStore,
        calendar: Calendar
    ) async {
        let streaks = StreakCalculator.compute(
            records: records,
            goals: goals,
            referenceDate: now,
            calendar: calendar
        )
        let evaluation = NotificationEvaluator.evaluate(
            todaySteps: todaySteps,
            dateKey: dateKey,
            now: now,
            goals: goals,
            streaks: streaks,
            settings: store.loadNotificationSettings(),
            alreadyNotifiedMilestones: store.notifiedMilestones(on: dateKey),
            calendar: calendar
        )

        let center = UNUserNotificationCenter.current()
        if !evaluation.toCancelIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: evaluation.toCancelIdentifiers)
        }

        guard !evaluation.immediateMilestones.isEmpty else { return }
        let notificationSettings = await center.notificationSettings()
        let status = notificationSettings.authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        for milestone in evaluation.immediateMilestones {
            let content = UNMutableNotificationContent()
            content.sound = .default
            switch milestone {
            case .dailyGoal:
                content.title = "Objectif quotidien atteint"
                content.body = "Bravo ! Vous avez atteint \(ChronoColorScale.formatSteps(goals.dailyGoal)) pas aujourd'hui."
            case .goldGoal:
                content.title = "Jour doré atteint"
                content.body = "Incroyable ! Vous avez franchi les \(ChronoColorScale.formatSteps(goals.goldGoal)) pas aujourd'hui."
            }

            let identifier = "steps.milestone.\(milestone.rawValue).\(dateKey)"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
            do {
                try await center.add(request)
                store.markMilestoneNotified(milestone.rawValue, on: dateKey)
            } catch {
                // Leave milestone unmarked so a future refresh can retry delivery.
            }
        }
    }
}

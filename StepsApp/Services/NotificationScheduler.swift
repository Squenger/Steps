import BackgroundTasks
import Foundation
import UserNotifications

public final class NotificationScheduler: @unchecked Sendable {
    public static let shared = NotificationScheduler()
    public static let backgroundTaskIdentifier = "com.squenger.steps.refresh"

    public init() {}

    public func authorizationStatus() async -> UNAuthorizationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus
    }

    public func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    public func apply(
        evaluation: NotificationEvaluation,
        goals: UserGoals,
        store: SharedStepStore = .shared,
        dateKey: String
    ) async {
        let center = UNUserNotificationCenter.current()

        if !evaluation.toCancelIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: evaluation.toCancelIdentifiers)
        }

        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else {
            return
        }

        for plan in evaluation.toSchedule {
            let content = UNMutableNotificationContent()
            content.title = plan.title
            content.body = plan.body
            content.sound = .default

            let components = DateComponents(hour: plan.hour, minute: plan.minute)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: plan.identifier,
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }

        for milestone in evaluation.immediateMilestones {
            guard !store.hasNotifiedMilestone(milestone.rawValue, on: dateKey) else {
                continue
            }

            let content = UNMutableNotificationContent()
            switch milestone {
            case .dailyGoal:
                content.title = "Objectif quotidien atteint"
                content.body = "Bravo, vous avez atteint \(ChronoColorScale.formatSteps(goals.dailyGoal)) pas aujourd'hui."
            case .goldGoal:
                content.title = "Jour doré atteint"
                content.body = "Cap bonus franchi : \(ChronoColorScale.formatSteps(goals.goldGoal)) pas atteints aujourd'hui."
            }
            content.sound = .default

            let identifier = "steps.milestone.\(milestone.rawValue).\(dateKey)"
            let request = UNNotificationRequest(
                identifier: identifier,
                content: content,
                trigger: nil
            )
            do {
                try await center.add(request)
                store.markMilestoneNotified(milestone.rawValue, on: dateKey)
            } catch {
                // Keep milestone unmarked so a future evaluation can retry delivery.
            }
        }
    }

    public func sendTestNotification() async -> Bool {
        var status = await authorizationStatus()
        if status == .notDetermined {
            let granted = await requestAuthorization()
            status = granted ? await authorizationStatus() : .denied
        }
        guard status == .authorized || status == .provisional else {
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = "Rappel de test"
        content.body = "Les notifications Steps sont actives sur cet iPhone."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "steps.test.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    public func scheduleNextBackgroundRefresh(
        settings: NotificationSettings,
        now: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) {
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTaskIdentifier)
        request.earliestBeginDate = Self.nextRefreshDate(settings: settings, now: now, calendar: calendar)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Simulator and restricted environments do not support BGTask submission.
        }
    }

    private static func nextRefreshDate(
        settings: NotificationSettings,
        now: Date,
        calendar: Calendar
    ) -> Date {
        var candidates: [(hour: Int, minute: Int)] = settings.customRules
            .filter(\.isEnabled)
            .map { (min(max($0.hour, 0), 23), min(max($0.minute, 0), 59)) }

        if settings.streakDangerEnabled {
            candidates.append((
                min(max(settings.streakDangerHour, 0), 23),
                min(max(settings.streakDangerMinute, 0), 59)
            ))
        }

        guard !candidates.isEmpty else {
            return now.addingTimeInterval(3 * 60 * 60)
        }

        let upcomingDates = candidates.compactMap { candidate in
            nextOccurrence(hour: candidate.hour, minute: candidate.minute, after: now, calendar: calendar)
        }

        guard let earliest = upcomingDates.min() else {
            return now.addingTimeInterval(3 * 60 * 60)
        }

        let leadTime = earliest.addingTimeInterval(-15 * 60)
        return max(now.addingTimeInterval(60), leadTime)
    }

    private static func nextOccurrence(
        hour: Int,
        minute: Int,
        after now: Date,
        calendar: Calendar
    ) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = hour
        components.minute = minute
        components.second = 0

        guard let todayCandidate = calendar.date(from: components) else {
            return nil
        }
        if todayCandidate > now {
            return todayCandidate
        }
        return calendar.date(byAdding: .day, value: 1, to: todayCandidate)
    }
}

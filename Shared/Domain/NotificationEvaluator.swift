import Foundation

public enum MilestoneKind: String, CaseIterable, Sendable {
    case dailyGoal = "daily_goal"
    case goldGoal = "gold_goal"
}

public struct ScheduledNotificationPlan: Equatable, Sendable {
    public let identifier: String
    public let title: String
    public let body: String
    public let hour: Int
    public let minute: Int

    public init(identifier: String, title: String, body: String, hour: Int, minute: Int) {
        self.identifier = identifier
        self.title = title
        self.body = body
        self.hour = hour
        self.minute = minute
    }
}

public struct NotificationEvaluation: Equatable, Sendable {
    public let toSchedule: [ScheduledNotificationPlan]
    public let toCancelIdentifiers: [String]
    public let immediateMilestones: [MilestoneKind]

    public init(
        toSchedule: [ScheduledNotificationPlan],
        toCancelIdentifiers: [String],
        immediateMilestones: [MilestoneKind]
    ) {
        self.toSchedule = toSchedule
        self.toCancelIdentifiers = toCancelIdentifiers
        self.immediateMilestones = immediateMilestones
    }
}

public enum NotificationEvaluator {
    public static func ruleIdentifier(for ruleID: UUID, dateKey: String) -> String {
        "steps.rule.\(ruleID.uuidString).\(dateKey)"
    }

    public static func streakDangerIdentifier(dateKey: String) -> String {
        "steps.streak_danger.\(dateKey)"
    }

    public static func evaluate(
        todaySteps: Int,
        dateKey: String,
        now: Date,
        goals: UserGoals,
        streaks: StreakReport,
        settings: NotificationSettings,
        alreadyNotifiedMilestones: Set<String>,
        calendar: Calendar = DateKey.isoCalendar
    ) -> NotificationEvaluation {
        let currentSteps = max(0, todaySteps)
        let dailyGoal = max(1, goals.dailyGoal)
        let goldGoal = max(dailyGoal + 1, goals.goldGoal)

        var toSchedule: [ScheduledNotificationPlan] = []
        var toCancelIdentifiers: [String] = []
        var immediateMilestones: [MilestoneKind] = []

        for rule in settings.customRules {
            let id = ruleIdentifier(for: rule.id, dateKey: dateKey)
            let required = rule.requiredSteps(for: dailyGoal)
            let hour = min(max(rule.hour, 0), 23)
            let minute = min(max(rule.minute, 0), 59)
            let fireDate = scheduledDate(for: dateKey, hour: hour, minute: minute, calendar: calendar)

            if !rule.isEnabled || currentSteps >= required || (fireDate.map { $0 <= now } ?? true) {
                toCancelIdentifiers.append(id)
            } else {
                let remaining = max(0, required - currentSteps)
                let body = "Vous êtes à \(ChronoColorScale.formatSteps(currentSteps)) pas (palier : \(ChronoColorScale.formatSteps(required))). Il reste \(ChronoColorScale.formatSteps(remaining)) pas."
                toSchedule.append(
                    ScheduledNotificationPlan(
                        identifier: id,
                        title: rule.title,
                        body: body,
                        hour: hour,
                        minute: minute
                    )
                )
            }
        }

        let dangerID = streakDangerIdentifier(dateKey: dateKey)
        let dangerHour = min(max(settings.streakDangerHour, 0), 23)
        let dangerMinute = min(max(settings.streakDangerMinute, 0), 59)
        let dangerDate = scheduledDate(for: dateKey, hour: dangerHour, minute: dangerMinute, calendar: calendar)

        if settings.streakDangerEnabled
            && streaks.currentDailyStreak > 0
            && currentSteps < dailyGoal
            && (dangerDate.map { $0 > now } ?? false) {
            let remaining = max(0, dailyGoal - currentSteps)
            let dayUnit = streaks.currentDailyStreak > 1 ? "jours" : "jour"
            toSchedule.append(
                ScheduledNotificationPlan(
                    identifier: dangerID,
                    title: "Série de \(streaks.currentDailyStreak) \(dayUnit) en jeu",
                    body: "Il reste \(ChronoColorScale.formatSteps(remaining)) pas pour atteindre \(ChronoColorScale.formatSteps(dailyGoal)) pas aujourd'hui.",
                    hour: dangerHour,
                    minute: dangerMinute
                )
            )
        } else {
            toCancelIdentifiers.append(dangerID)
        }

        if settings.dailyGoalCongratsEnabled
            && currentSteps >= dailyGoal
            && !alreadyNotifiedMilestones.contains(MilestoneKind.dailyGoal.rawValue) {
            immediateMilestones.append(.dailyGoal)
        }

        if settings.goldGoalCongratsEnabled
            && currentSteps >= goldGoal
            && !alreadyNotifiedMilestones.contains(MilestoneKind.goldGoal.rawValue) {
            immediateMilestones.append(.goldGoal)
        }

        return NotificationEvaluation(
            toSchedule: toSchedule,
            toCancelIdentifiers: toCancelIdentifiers,
            immediateMilestones: immediateMilestones
        )
    }

    private static func scheduledDate(for dateKey: String, hour: Int, minute: Int, calendar: Calendar) -> Date? {
        guard let dayStart = DateKey.date(from: dateKey, calendar: calendar) else { return nil }
        var components = calendar.dateComponents([.year, .month, .day], from: dayStart)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }
}

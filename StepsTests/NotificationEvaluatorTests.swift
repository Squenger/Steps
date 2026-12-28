import XCTest
@testable import Steps

final class NotificationEvaluatorTests: XCTestCase {
    private static let parisCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Paris")!
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        cal.locale = Locale(identifier: "fr_FR")
        return cal
    }()

    private let dateKey = "2026-05-06"
    private let defaultGoals = UserGoals.defaultGoals

    private func makeDate(hour: Int, minute: Int) -> Date {
        let components = DateComponents(year: 2026, month: 5, day: 6, hour: hour, minute: minute)
        return Self.parisCalendar.date(from: components)!
    }

    private func makeStreak(daily: Int) -> StreakReport {
        StreakReport(
            currentDailyStreak: daily,
            bestDailyStreak: daily,
            currentWeeklyStreak: 0,
            bestWeeklyStreak: 0,
            jokersRemainingThisWeek: 1,
            autoAppliedJokerDateKeys: []
        )
    }

    func testDefaultRuleScheduledAt10AMBelow50Percent() {
        let settings = NotificationSettings.defaultSettings
        let ruleID = NotificationEvaluator.ruleIdentifier(for: settings.customRules[0].id, dateKey: dateKey)
        let dangerID = NotificationEvaluator.streakDangerIdentifier(dateKey: dateKey)

        let eval = NotificationEvaluator.evaluate(
            todaySteps: 3_000,
            dateKey: dateKey,
            now: makeDate(hour: 10, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 0),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )

        let scheduled = eval.toSchedule.first { $0.identifier == ruleID }
        XCTAssertNotNil(scheduled)
        XCTAssertEqual(scheduled?.hour, 16)
        XCTAssertEqual(scheduled?.minute, 0)
        XCTAssertEqual(scheduled?.title, "Objectif mi-parcours")
        XCTAssertEqual(scheduled?.body, "Vous êtes à 3 000 pas (palier : 5 000). Il reste 2 000 pas.")
        XCTAssertTrue(eval.toCancelIdentifiers.contains(dangerID))
        XCTAssertTrue(eval.immediateMilestones.isEmpty)
    }

    func testDefaultRuleCancelledWhenThresholdReached() {
        let settings = NotificationSettings.defaultSettings
        let ruleID = NotificationEvaluator.ruleIdentifier(for: settings.customRules[0].id, dateKey: dateKey)

        let eval = NotificationEvaluator.evaluate(
            todaySteps: 5_000,
            dateKey: dateKey,
            now: makeDate(hour: 10, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 0),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )

        XCTAssertFalse(eval.toSchedule.contains { $0.identifier == ruleID })
        XCTAssertTrue(eval.toCancelIdentifiers.contains(ruleID))
    }

    func testDefaultRuleCancelledWhenScheduledTimePassed() {
        let settings = NotificationSettings.defaultSettings
        let ruleID = NotificationEvaluator.ruleIdentifier(for: settings.customRules[0].id, dateKey: dateKey)

        let after = NotificationEvaluator.evaluate(
            todaySteps: 3_000,
            dateKey: dateKey,
            now: makeDate(hour: 16, minute: 5),
            goals: defaultGoals,
            streaks: makeStreak(daily: 0),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertFalse(after.toSchedule.contains { $0.identifier == ruleID })
        XCTAssertTrue(after.toCancelIdentifiers.contains(ruleID))

        let exact = NotificationEvaluator.evaluate(
            todaySteps: 3_000,
            dateKey: dateKey,
            now: makeDate(hour: 16, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 0),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertFalse(exact.toSchedule.contains { $0.identifier == ruleID })
        XCTAssertTrue(exact.toCancelIdentifiers.contains(ruleID))
    }

    func testDisabledRuleAlwaysCancelled() {
        var settings = NotificationSettings.defaultSettings
        settings.customRules[0].isEnabled = false
        let ruleID = NotificationEvaluator.ruleIdentifier(for: settings.customRules[0].id, dateKey: dateKey)

        let eval = NotificationEvaluator.evaluate(
            todaySteps: 0,
            dateKey: dateKey,
            now: makeDate(hour: 10, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 0),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )

        XCTAssertFalse(eval.toSchedule.contains { $0.identifier == ruleID })
        XCTAssertTrue(eval.toCancelIdentifiers.contains(ruleID))
    }

    func testAbsoluteStepsThresholdRule() {
        let customRule = ConditionalReminderRule(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000001330")!,
            title: "Marche déjeuner",
            hour: 13,
            minute: 30,
            thresholdKind: .absoluteSteps,
            thresholdValue: 4_000,
            isEnabled: true
        )
        let ruleID = NotificationEvaluator.ruleIdentifier(for: customRule.id, dateKey: dateKey)
        let settings = NotificationSettings(customRules: [customRule], streakDangerEnabled: false)
        let goals = UserGoals(dailyGoal: 12_000, goldGoal: 18_000, weeklyAverageGoal: 12_000, weeklyJokerLimit: 1)

        let below = NotificationEvaluator.evaluate(
            todaySteps: 3_999,
            dateKey: dateKey,
            now: makeDate(hour: 11, minute: 0),
            goals: goals,
            streaks: makeStreak(daily: 0),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        let scheduled = below.toSchedule.first { $0.identifier == ruleID }
        XCTAssertNotNil(scheduled)
        XCTAssertEqual(scheduled?.hour, 13)
        XCTAssertEqual(scheduled?.minute, 30)

        let reached = NotificationEvaluator.evaluate(
            todaySteps: 4_000,
            dateKey: dateKey,
            now: makeDate(hour: 11, minute: 0),
            goals: goals,
            streaks: makeStreak(daily: 0),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertFalse(reached.toSchedule.contains { $0.identifier == ruleID })
        XCTAssertTrue(reached.toCancelIdentifiers.contains(ruleID))
    }

    func testStreakDangerAlertConditions() {
        let dangerID = NotificationEvaluator.streakDangerIdentifier(dateKey: dateKey)
        let enabledSettings = NotificationSettings(customRules: [], streakDangerEnabled: true)
        let disabledSettings = NotificationSettings(customRules: [], streakDangerEnabled: false)

        let plural = NotificationEvaluator.evaluate(
            todaySteps: 4_000,
            dateKey: dateKey,
            now: makeDate(hour: 18, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 5),
            settings: enabledSettings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        let pluralPlan = plural.toSchedule.first { $0.identifier == dangerID }
        XCTAssertNotNil(pluralPlan)
        XCTAssertEqual(pluralPlan?.hour, 20)
        XCTAssertEqual(pluralPlan?.minute, 30)
        XCTAssertEqual(pluralPlan?.title, "Série de 5 jours en jeu")

        let singular = NotificationEvaluator.evaluate(
            todaySteps: 4_000,
            dateKey: dateKey,
            now: makeDate(hour: 18, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 1),
            settings: enabledSettings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(singular.toSchedule.first { $0.identifier == dangerID }?.title, "Série de 1 jour en jeu")

        let zeroStreak = NotificationEvaluator.evaluate(
            todaySteps: 4_000,
            dateKey: dateKey,
            now: makeDate(hour: 18, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 0),
            settings: enabledSettings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(zeroStreak.toCancelIdentifiers.contains(dangerID))

        let goalReached = NotificationEvaluator.evaluate(
            todaySteps: 10_000,
            dateKey: dateKey,
            now: makeDate(hour: 18, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 5),
            settings: enabledSettings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(goalReached.toCancelIdentifiers.contains(dangerID))

        let disabled = NotificationEvaluator.evaluate(
            todaySteps: 4_000,
            dateKey: dateKey,
            now: makeDate(hour: 18, minute: 0),
            goals: defaultGoals,
            streaks: makeStreak(daily: 5),
            settings: disabledSettings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(disabled.toCancelIdentifiers.contains(dangerID))

        let pastTime = NotificationEvaluator.evaluate(
            todaySteps: 4_000,
            dateKey: dateKey,
            now: makeDate(hour: 20, minute: 31),
            goals: defaultGoals,
            streaks: makeStreak(daily: 5),
            settings: enabledSettings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(pastTime.toCancelIdentifiers.contains(dangerID))
    }

    func testImmediateMilestonesAndDeduplication() {
        let settings = NotificationSettings.defaultSettings
        let now = makeDate(hour: 18, minute: 0)

        let dailyFirst = NotificationEvaluator.evaluate(
            todaySteps: 10_000,
            dateKey: dateKey,
            now: now,
            goals: defaultGoals,
            streaks: makeStreak(daily: 2),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(dailyFirst.immediateMilestones, [.dailyGoal])

        let dailySuppressed = NotificationEvaluator.evaluate(
            todaySteps: 10_000,
            dateKey: dateKey,
            now: now,
            goals: defaultGoals,
            streaks: makeStreak(daily: 2),
            settings: settings,
            alreadyNotifiedMilestones: [MilestoneKind.dailyGoal.rawValue],
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(dailySuppressed.immediateMilestones.isEmpty)

        let bothNew = NotificationEvaluator.evaluate(
            todaySteps: 15_000,
            dateKey: dateKey,
            now: now,
            goals: defaultGoals,
            streaks: makeStreak(daily: 2),
            settings: settings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(bothNew.immediateMilestones, [.dailyGoal, .goldGoal])

        let onlyGoldNew = NotificationEvaluator.evaluate(
            todaySteps: 15_000,
            dateKey: dateKey,
            now: now,
            goals: defaultGoals,
            streaks: makeStreak(daily: 2),
            settings: settings,
            alreadyNotifiedMilestones: [MilestoneKind.dailyGoal.rawValue],
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(onlyGoldNew.immediateMilestones, [.goldGoal])

        let bothSuppressed = NotificationEvaluator.evaluate(
            todaySteps: 15_000,
            dateKey: dateKey,
            now: now,
            goals: defaultGoals,
            streaks: makeStreak(daily: 2),
            settings: settings,
            alreadyNotifiedMilestones: [MilestoneKind.dailyGoal.rawValue, MilestoneKind.goldGoal.rawValue],
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(bothSuppressed.immediateMilestones.isEmpty)

        var mutedSettings = settings
        mutedSettings.dailyGoalCongratsEnabled = false
        mutedSettings.goldGoalCongratsEnabled = false
        let muted = NotificationEvaluator.evaluate(
            todaySteps: 15_000,
            dateKey: dateKey,
            now: now,
            goals: defaultGoals,
            streaks: makeStreak(daily: 2),
            settings: mutedSettings,
            alreadyNotifiedMilestones: [],
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(muted.immediateMilestones.isEmpty)
    }
}

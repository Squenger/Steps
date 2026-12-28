import XCTest
@testable import Steps

final class SharedStepStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: SharedStepStore!

    override func setUp() {
        super.setUp()
        suiteName = "steps.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        store = SharedStepStore(userDefaults: defaults)
    }

    override func tearDown() {
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        store = nil
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testUpsertRecordsPreservesRecordsOlderThanSevenDays() {
        let older = StepDayRecord(dateKey: "2026-04-01", steps: 9_123)
        store.saveRecords(["2026-04-01": older])

        let recent = (1...7).map { day in
            StepDayRecord(dateKey: String(format: "2026-05-%02d", day), steps: day * 1_000)
        }
        let merged = store.upsertRecords(recent)

        XCTAssertEqual(merged.count, 8)
        XCTAssertEqual(merged["2026-04-01"]?.steps, 9_123)
        XCTAssertEqual(store.loadRecords()["2026-04-01"]?.steps, 9_123)
        XCTAssertEqual(store.loadRecords()["2026-05-07"]?.steps, 7_000)
    }

    func testUpsertRecordsPreservesExistingJokerAndNonZeroMetrics() {
        let laterDate = Date(timeIntervalSince1970: 1_778_100_000)
        let earlierDate = Date(timeIntervalSince1970: 1_778_000_000)

        store.saveRecords([
            "2026-05-06": StepDayRecord(
                dateKey: "2026-05-06",
                steps: 4_000,
                distanceMeters: 3_200.5,
                floorsAscended: 9,
                usedJoker: true,
                lastUpdated: laterDate
            )
        ])

        let afterZeroMetrics = store.upsertRecords([
            StepDayRecord(
                dateKey: "2026-05-06",
                steps: 6_500,
                distanceMeters: 0,
                floorsAscended: 0,
                usedJoker: false,
                lastUpdated: earlierDate
            )
        ])

        let first = afterZeroMetrics["2026-05-06"]
        XCTAssertEqual(first?.steps, 6_500)
        XCTAssertEqual(first?.distanceMeters, 3_200.5)
        XCTAssertEqual(first?.floorsAscended, 9)
        XCTAssertEqual(first?.usedJoker, true)
        XCTAssertEqual(first?.lastUpdated, laterDate)

        let afterUpdatedMetrics = store.upsertRecords([
            StepDayRecord(
                dateKey: "2026-05-06",
                steps: 8_200,
                distanceMeters: 5_100.0,
                floorsAscended: 14,
                usedJoker: false,
                lastUpdated: laterDate.addingTimeInterval(600)
            )
        ])

        let second = afterUpdatedMetrics["2026-05-06"]
        XCTAssertEqual(second?.steps, 8_200)
        XCTAssertEqual(second?.distanceMeters, 5_100.0)
        XCTAssertEqual(second?.floorsAscended, 14)
        XCTAssertEqual(second?.usedJoker, true)
    }

    func testSetJokerTogglesExistingAndCreatesNewRecord() {
        store.setJoker(for: "2026-05-06", enabled: true)
        XCTAssertEqual(store.loadRecords()["2026-05-06"]?.steps, 0)
        XCTAssertEqual(store.loadRecords()["2026-05-06"]?.usedJoker, true)

        store.setJoker(for: "2026-05-06", enabled: false)
        XCTAssertEqual(store.loadRecords()["2026-05-06"]?.usedJoker, false)

        store.saveRecords([
            "2026-05-07": StepDayRecord(dateKey: "2026-05-07", steps: 7_500, usedJoker: false)
        ])
        store.setJoker(for: "2026-05-07", enabled: true)
        XCTAssertEqual(store.loadRecords()["2026-05-07"]?.steps, 7_500)
        XCTAssertEqual(store.loadRecords()["2026-05-07"]?.usedJoker, true)

        store.setJoker(for: "2026-05-07", enabled: false)
        XCTAssertEqual(store.loadRecords()["2026-05-07"]?.steps, 7_500)
        XCTAssertEqual(store.loadRecords()["2026-05-07"]?.usedJoker, false)
    }

    func testGoalsNotificationSettingsAndSnapshotRoundTrip() {
        XCTAssertEqual(store.loadGoals(), .defaultGoals)
        let defaultSettings = store.loadNotificationSettings()
        XCTAssertEqual(defaultSettings, .defaultSettings)
        XCTAssertEqual(defaultSettings.customRules.count, 1)
        XCTAssertEqual(defaultSettings.customRules[0].hour, 16)
        XCTAssertEqual(defaultSettings.customRules[0].minute, 0)
        XCTAssertEqual(defaultSettings.customRules[0].thresholdKind, .percentage)
        XCTAssertEqual(defaultSettings.customRules[0].thresholdValue, 50)
        XCTAssertNil(store.loadSnapshot())

        let customGoals = UserGoals(dailyGoal: 12_000, goldGoal: 18_000, weeklyAverageGoal: 11_000, weeklyJokerLimit: 2)
        store.saveGoals(customGoals)
        XCTAssertEqual(store.loadGoals(), customGoals)

        let customSettings = NotificationSettings(
            customRules: [
                ConditionalReminderRule(
                    id: UUID(uuidString: "00000000-0000-0000-0000-000000001800")!,
                    title: "Soirée",
                    hour: 18,
                    minute: 30,
                    thresholdKind: .absoluteSteps,
                    thresholdValue: 8_000,
                    isEnabled: true
                )
            ],
            streakDangerEnabled: false,
            streakDangerHour: 21,
            streakDangerMinute: 0,
            dailyGoalCongratsEnabled: true,
            goldGoalCongratsEnabled: false
        )
        store.saveNotificationSettings(customSettings)
        XCTAssertEqual(store.loadNotificationSettings(), customSettings)

        let snapshot = WidgetSnapshot(
            dateKey: "2026-05-06",
            todaySteps: 8_400,
            dailyGoal: 12_000,
            goldGoal: 18_000,
            weeklyAverageGoal: 11_000,
            weeklyAverage: 10_200,
            dailyStreak: 6,
            weeklyStreak: 1,
            jokersRemaining: 2,
            usedJokerToday: false,
            lastUpdated: Date(timeIntervalSince1970: 1_778_060_000)
        )
        store.saveSnapshot(snapshot)
        XCTAssertEqual(store.loadSnapshot(), snapshot)
    }

    func testMilestonePersistenceAndPruningOlderThan30Days() {
        store.markMilestoneNotified("daily_goal", on: "2026-04-01")
        store.markMilestoneNotified("daily_goal", on: "2026-04-09")
        store.markMilestoneNotified("daily_goal", on: "2026-04-10")

        store.markMilestoneNotified("daily_goal", on: "2026-05-10")
        store.markMilestoneNotified("gold_goal", on: "2026-05-10")

        XCTAssertTrue(store.hasNotifiedMilestone("daily_goal", on: "2026-05-10"))
        XCTAssertTrue(store.hasNotifiedMilestone("gold_goal", on: "2026-05-10"))
        XCTAssertEqual(store.notifiedMilestones(on: "2026-05-10"), ["daily_goal", "gold_goal"])
        XCTAssertTrue(store.hasNotifiedMilestone("daily_goal", on: "2026-04-10"))
        XCTAssertFalse(store.hasNotifiedMilestone("daily_goal", on: "2026-04-09"))
        XCTAssertFalse(store.hasNotifiedMilestone("daily_goal", on: "2026-04-01"))
    }

    func testResolvedAppGroupIDWithoutALTAppGroupsDoesNotCrash() {
        let testBundle = Bundle(for: SharedStepStoreTests.self)
        let resolved = SharedStepStore.resolvedAppGroupID(bundle: testBundle)
        XCTAssertTrue(resolved == nil || resolved == SharedStepStore.defaultAppGroupID)
        XCTAssertNil(store.activeAppGroupID)
    }
}

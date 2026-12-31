import XCTest
@testable import Steps

final class StreakCalculatorTests: XCTestCase {
    private static let parisCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Paris")!
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        cal.locale = Locale(identifier: "fr_FR")
        return cal
    }()

    private let defaultGoals = UserGoals(
        dailyGoal: 10_000,
        goldGoal: 15_000,
        weeklyAverageGoal: 10_000,
        weeklyJokerLimit: 1
    )

    private func makeDate(year: Int, month: Int, day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return Self.parisCalendar.date(from: components)!
    }

    private func makeRecords(_ entries: [(String, Int, Bool)]) -> [String: StepDayRecord] {
        var result: [String: StepDayRecord] = [:]
        for (key, steps, usedJoker) in entries {
            result[key] = StepDayRecord(dateKey: key, steps: steps, usedJoker: usedJoker)
        }
        return result
    }

    func testEmptyRecordsReturnZeroStreaksAndFullJokerAllowance() {
        let report = StreakCalculator.compute(
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 5, day: 7),
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(report.currentDailyStreak, 0)
        XCTAssertEqual(report.bestDailyStreak, 0)
        XCTAssertEqual(report.currentGoldStreak, 0)
        XCTAssertEqual(report.bestGoldStreak, 0)
        XCTAssertEqual(report.currentWeeklyStreak, 0)
        XCTAssertEqual(report.bestWeeklyStreak, 0)
        XCTAssertEqual(report.jokersRemainingThisWeek, 1)
        XCTAssertTrue(report.autoAppliedJokerDateKeys.isEmpty)
    }

    func testConsecutiveDailyStreakAndTodayInProgress() {
        let thursday = makeDate(year: 2026, month: 5, day: 7, hour: 10)
        var records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 12_000, false),
            ("2026-05-06", 10_000, false),
            ("2026-05-07", 2_000, false)
        ])

        let inProgress = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: thursday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(inProgress.currentDailyStreak, 3)
        XCTAssertEqual(inProgress.bestDailyStreak, 3)
        XCTAssertEqual(inProgress.jokersRemainingThisWeek, 1)
        XCTAssertTrue(inProgress.autoAppliedJokerDateKeys.isEmpty)

        records["2026-05-07"]?.steps = 10_000
        let completed = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: thursday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(completed.currentDailyStreak, 4)
        XCTAssertEqual(completed.bestDailyStreak, 4)
    }

    func testSingleMissedPastDayAutoAppliesJokerAndPreservesStreak() {
        let friday = makeDate(year: 2026, month: 5, day: 8)
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 10_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-08", 4_000, false)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: friday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(report.currentDailyStreak, 3)
        XCTAssertEqual(report.bestDailyStreak, 3)
        XCTAssertEqual(report.autoAppliedJokerDateKeys, ["2026-05-06"])
        XCTAssertEqual(report.jokersRemainingThisWeek, 0)
    }

    func testTwoMissedDaysInSameISOWeekBreakDailyStreak() {
        let saturday = makeDate(year: 2026, month: 5, day: 9)
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 10_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-09", 0, false)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: saturday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(report.currentDailyStreak, 0)
        XCTAssertEqual(report.bestDailyStreak, 3)
        XCTAssertEqual(report.autoAppliedJokerDateKeys, ["2026-05-06"])
        XCTAssertEqual(report.jokersRemainingThisWeek, 0)
    }

    func testJokerResetsEveryMondayAcrossISOWeekBoundary() {
        let tuesdayNextWeek = makeDate(year: 2026, month: 5, day: 12)
        // Sunday 2026-05-10 uses W19's joker; Monday 2026-05-11 uses W20's fresh joker.
        let records = makeRecords([
            ("2026-05-08", 10_000, false),
            ("2026-05-09", 10_000, false),
            ("2026-05-12", 10_000, false)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: tuesdayNextWeek,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(report.currentDailyStreak, 3)
        XCTAssertEqual(report.bestDailyStreak, 3)
        XCTAssertEqual(report.autoAppliedJokerDateKeys, ["2026-05-10", "2026-05-11"])
        XCTAssertEqual(report.jokersRemainingThisWeek, 0)
    }

    func testManualJokerOnTodayConsumesAllowanceAndPreservesStreak() {
        let wednesday = makeDate(year: 2026, month: 5, day: 6, hour: 18)
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 10_000, false),
            ("2026-05-06", 1_500, true)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(report.currentDailyStreak, 2)
        XCTAssertEqual(report.bestDailyStreak, 2)
        XCTAssertEqual(report.jokersRemainingThisWeek, 0)
        XCTAssertTrue(report.autoAppliedJokerDateKeys.isEmpty)
    }

    func testManualJokerOnPastDayBlocksAutoJokerInSameWeek() {
        let friday = makeDate(year: 2026, month: 5, day: 8)
        // Explicit joker on Thursday reserves W19's single slot so Wednesday's miss breaks the streak.
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 10_000, false),
            ("2026-05-07", 3_000, true),
            ("2026-05-08", 10_000, false)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: friday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(report.currentDailyStreak, 1)
        XCTAssertEqual(report.bestDailyStreak, 2)
        XCTAssertTrue(report.autoAppliedJokerDateKeys.isEmpty)
        XCTAssertEqual(report.jokersRemainingThisWeek, 0)
    }

    func testWeeklyStreakWithMissingWeekAndCurrentWeekThreshold() {
        let tuesdayW23 = makeDate(year: 2026, month: 6, day: 2)
        var records = makeRecords([
            // W19: avg 10 000
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 10_000, false),
            ("2026-05-06", 10_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-08", 10_000, false),
            ("2026-05-09", 10_000, false),
            ("2026-05-10", 10_000, false),
            // W20: avg 10 000 despite uneven days
            ("2026-05-11", 14_000, false),
            ("2026-05-12", 6_000, false),
            ("2026-05-13", 10_000, false),
            ("2026-05-14", 10_000, false),
            ("2026-05-15", 10_000, false),
            ("2026-05-16", 10_000, false),
            ("2026-05-17", 10_000, false),
            // W21 (2026-05-18..2026-05-24) intentionally empty -> resets weekly streak
            // W22: avg 10 500
            ("2026-05-25", 10_500, false),
            ("2026-05-26", 10_500, false),
            ("2026-05-27", 10_500, false),
            ("2026-05-28", 10_500, false),
            ("2026-05-29", 10_500, false),
            ("2026-05-30", 10_500, false),
            ("2026-05-31", 10_500, false),
            // W23 elapsed (Mon-Tue): avg 10 500 >= 10 000
            ("2026-06-01", 10_000, false),
            ("2026-06-02", 11_000, false)
        ])

        let meetingCurrent = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: tuesdayW23,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(meetingCurrent.currentWeeklyStreak, 2)
        XCTAssertEqual(meetingCurrent.bestWeeklyStreak, 2)

        // W22 ends with an active daily streak, so Monday's miss triggers W23's auto-joker and is excluded from the average.
        records["2026-06-01"]?.steps = 8_000
        records["2026-06-02"]?.steps = 10_000
        let autoJokerExcluded = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: tuesdayW23,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(autoJokerExcluded.currentWeeklyStreak, 2)
        XCTAssertEqual(autoJokerExcluded.bestWeeklyStreak, 2)

        records["2026-06-02"]?.steps = 9_000
        let belowCurrent = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: tuesdayW23,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(belowCurrent.currentWeeklyStreak, 1)
        XCTAssertEqual(belowCurrent.bestWeeklyStreak, 2)
    }

    func testJokerExcludesProtectedDayFromWeeklyAverageGoal() {
        let mondayW20 = makeDate(year: 2026, month: 5, day: 11)
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 10_000, false),
            ("2026-05-06", 10_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-08", 10_000, false),
            ("2026-05-09", 10_000, false),
            ("2026-05-10", 0, true)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: mondayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(report.currentWeeklyStreak, 1)
        XCTAssertEqual(report.bestWeeklyStreak, 1)
    }

    func testBestStreaksPreserveHistoricalPeaksAfterBreak() {
        let mondayW22 = makeDate(year: 2026, month: 5, day: 25)
        var entries: [(String, Int, Bool)] = []
        for dayOffset in 0..<14 {
            let key = DateKey.addingDays(dayOffset, to: "2026-05-04", calendar: Self.parisCalendar)
            entries.append((key, 10_000, false))
        }
        for dayOffset in 0..<7 {
            let key = DateKey.addingDays(dayOffset, to: "2026-05-18", calendar: Self.parisCalendar)
            entries.append((key, 2_000, false))
        }
        entries.append(("2026-05-25", 10_000, false))

        let report = StreakCalculator.compute(
            records: makeRecords(entries),
            goals: defaultGoals,
            referenceDate: mondayW22,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(report.currentDailyStreak, 1)
        XCTAssertEqual(report.bestDailyStreak, 14)
        XCTAssertEqual(report.currentWeeklyStreak, 1)
        XCTAssertEqual(report.bestWeeklyStreak, 2)
    }

    func testConsecutiveGoldStreakAndTodayInProgress() {
        let thursday = makeDate(year: 2026, month: 5, day: 7, hour: 10)
        var records = makeRecords([
            ("2026-05-04", 15_000, false),
            ("2026-05-05", 16_200, false),
            ("2026-05-06", 15_500, false),
            ("2026-05-07", 12_000, false)
        ])

        let inProgress = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: thursday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(inProgress.currentDailyStreak, 4)
        XCTAssertEqual(inProgress.bestDailyStreak, 4)
        XCTAssertEqual(inProgress.currentGoldStreak, 3)
        XCTAssertEqual(inProgress.bestGoldStreak, 3)

        records["2026-05-07"]?.steps = 15_000
        let completed = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: thursday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(completed.currentDailyStreak, 4)
        XCTAssertEqual(completed.currentGoldStreak, 4)
        XCTAssertEqual(completed.bestGoldStreak, 4)
    }

    func testNormalGoalAndJokerDaysResetGoldStreakWhilePreservingDailyStreak() {
        let thursday = makeDate(year: 2026, month: 5, day: 7, hour: 18)

        let normalBreak = StreakCalculator.compute(
            records: makeRecords([
                ("2026-05-04", 16_000, false),
                ("2026-05-05", 15_500, false),
                ("2026-05-06", 12_000, false),
                ("2026-05-07", 15_200, false)
            ]),
            goals: defaultGoals,
            referenceDate: thursday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(normalBreak.currentDailyStreak, 4)
        XCTAssertEqual(normalBreak.bestDailyStreak, 4)
        XCTAssertEqual(normalBreak.currentGoldStreak, 1)
        XCTAssertEqual(normalBreak.bestGoldStreak, 2)

        let autoJokerBreak = StreakCalculator.compute(
            records: makeRecords([
                ("2026-05-04", 16_000, false),
                ("2026-05-05", 15_500, false),
                ("2026-05-06", 4_000, false),
                ("2026-05-07", 15_200, false)
            ]),
            goals: defaultGoals,
            referenceDate: thursday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(autoJokerBreak.autoAppliedJokerDateKeys, ["2026-05-06"])
        XCTAssertEqual(autoJokerBreak.currentDailyStreak, 3)
        XCTAssertEqual(autoJokerBreak.bestDailyStreak, 3)
        XCTAssertEqual(autoJokerBreak.currentGoldStreak, 1)
        XCTAssertEqual(autoJokerBreak.bestGoldStreak, 2)

        let manualJokerBreak = StreakCalculator.compute(
            records: makeRecords([
                ("2026-05-04", 16_000, false),
                ("2026-05-05", 15_500, false),
                ("2026-05-06", 3_000, true),
                ("2026-05-07", 15_200, false)
            ]),
            goals: defaultGoals,
            referenceDate: thursday,
            calendar: Self.parisCalendar
        )
        XCTAssertTrue(manualJokerBreak.autoAppliedJokerDateKeys.isEmpty)
        XCTAssertEqual(manualJokerBreak.currentDailyStreak, 3)
        XCTAssertEqual(manualJokerBreak.bestDailyStreak, 3)
        XCTAssertEqual(manualJokerBreak.currentGoldStreak, 1)
        XCTAssertEqual(manualJokerBreak.bestGoldStreak, 2)
    }

    func testGoldStreakBoundary14999Vs15000() {
        let wednesday = makeDate(year: 2026, month: 5, day: 6, hour: 18)
        let pastBoundary = StreakCalculator.compute(
            records: makeRecords([
                ("2026-05-04", 15_000, false),
                ("2026-05-05", 14_999, false),
                ("2026-05-06", 15_000, false)
            ]),
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(pastBoundary.currentDailyStreak, 3)
        XCTAssertEqual(pastBoundary.currentGoldStreak, 1)
        XCTAssertEqual(pastBoundary.bestGoldStreak, 1)

        let todayInProgressBoundary = StreakCalculator.compute(
            records: makeRecords([
                ("2026-05-05", 15_000, false),
                ("2026-05-06", 14_999, false)
            ]),
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(todayInProgressBoundary.currentDailyStreak, 2)
        XCTAssertEqual(todayInProgressBoundary.currentGoldStreak, 1)
        XCTAssertEqual(todayInProgressBoundary.bestGoldStreak, 1)
    }

    func testBestGoldStreakSurvivesMultipleBreaks() {
        let tuesdayW20 = makeDate(year: 2026, month: 5, day: 12, hour: 18)
        let records = makeRecords([
            ("2026-05-04", 15_000, false),
            ("2026-05-05", 15_400, false),
            ("2026-05-06", 16_100, false),
            ("2026-05-07", 12_000, false),
            ("2026-05-08", 15_800, false),
            ("2026-05-09", 2_000, false),
            ("2026-05-10", 2_500, false),
            ("2026-05-11", 15_200, false),
            ("2026-05-12", 15_600, false)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: tuesdayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(report.currentGoldStreak, 2)
        XCTAssertEqual(report.bestGoldStreak, 3)
    }

    func testWeeklyStreakExcludesManualAndAutoJokerWithNonZeroSteps() {
        let mondayW20 = makeDate(year: 2026, month: 5, day: 11)

        let manualRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, true)
        ])
        let manualReport = StreakCalculator.compute(
            records: manualRecords,
            goals: defaultGoals,
            referenceDate: mondayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(manualReport.currentWeeklyStreak, 1)
        XCTAssertEqual(manualReport.bestWeeklyStreak, 1)
        XCTAssertTrue(manualReport.autoAppliedJokerDateKeys.isEmpty)

        let autoRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, false)
        ])
        let autoReport = StreakCalculator.compute(
            records: autoRecords,
            goals: defaultGoals,
            referenceDate: mondayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(autoReport.autoAppliedJokerDateKeys, ["2026-05-10"])
        XCTAssertEqual(autoReport.currentWeeklyStreak, 1)
        XCTAssertEqual(autoReport.bestWeeklyStreak, 1)
    }

    func testWeeklyStreakStillFailsWhenNonJokerDaysAverageBelowGoal() {
        let mondayW20 = makeDate(year: 2026, month: 5, day: 11)
        let records = makeRecords([
            ("2026-05-04", 9_200, false),
            ("2026-05-05", 9_200, false),
            ("2026-05-06", 9_200, false),
            ("2026-05-07", 9_200, false),
            ("2026-05-08", 9_200, false),
            ("2026-05-09", 9_200, false),
            ("2026-05-10", 1_000, true)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: mondayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(report.currentWeeklyStreak, 0)
        XCTAssertEqual(report.bestWeeklyStreak, 0)
    }

    func testWeeklyStreakHandlesSingleElapsedJokerDayInCurrentWeek() {
        let mondayW20 = makeDate(year: 2026, month: 5, day: 11, hour: 15)
        let records = makeRecords([
            ("2026-05-11", 3_000, true)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: mondayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(report.currentWeeklyStreak, 0)
        XCTAssertEqual(report.bestWeeklyStreak, 0)
        XCTAssertEqual(report.jokersRemainingThisWeek, 0)
    }

    func testWeeklyStreakDoesNotExcludeGoalReachedDayWithUsedJoker() {
        let mondayW20 = makeDate(year: 2026, month: 5, day: 11)
        let goals = UserGoals(
            dailyGoal: 10_000,
            goldGoal: 15_000,
            weeklyAverageGoal: 10_500,
            weeklyJokerLimit: 1
        )
        // Mon–Sat avg 10 500; Sun hit dailyGoal (10 000) so it stays counted: 73 000 / 7 = 10 428 < 10 500.
        let records = makeRecords([
            ("2026-05-04", 10_500, false),
            ("2026-05-05", 10_500, false),
            ("2026-05-06", 10_500, false),
            ("2026-05-07", 10_500, false),
            ("2026-05-08", 10_500, false),
            ("2026-05-09", 10_500, false),
            ("2026-05-10", 10_000, true)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: goals,
            referenceDate: mondayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(report.currentWeeklyStreak, 0)
        XCTAssertEqual(report.bestWeeklyStreak, 0)
    }

    func testWeeklyStreakWithZeroJokerLimitDoesNotExcludeJokerDay() {
        let mondayW20 = makeDate(year: 2026, month: 5, day: 11)
        let goals = UserGoals(
            dailyGoal: 10_000,
            goldGoal: 15_000,
            weeklyAverageGoal: 10_000,
            weeklyJokerLimit: 0
        )
        let records = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, true)
        ])

        let report = StreakCalculator.compute(
            records: records,
            goals: goals,
            referenceDate: mondayW20,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(report.currentWeeklyStreak, 0)
        XCTAssertEqual(report.bestWeeklyStreak, 0)
        XCTAssertEqual(report.jokersRemainingThisWeek, 0)
    }
}

import XCTest
@testable import Steps

final class StepMetricsEngineTests: XCTestCase {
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

    func testDailyProgressThresholds() {
        let zero = StepMetricsEngine.dailyProgress(steps: 0, goals: defaultGoals)
        XCTAssertEqual(zero.tier, .inProgress)
        XCTAssertEqual(zero.mainRatio, 0.0, accuracy: 0.0001)
        XCTAssertEqual(zero.goldRatio, 0.0, accuracy: 0.0001)
        XCTAssertEqual(zero.percentage, 0)
        XCTAssertEqual(zero.remainingForMain, 10_000)
        XCTAssertEqual(zero.remainingForGold, 15_000)

        let half = StepMetricsEngine.dailyProgress(steps: 5_000, goals: defaultGoals)
        XCTAssertEqual(half.tier, .inProgress)
        XCTAssertEqual(half.mainRatio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(half.goldRatio, 0.0, accuracy: 0.0001)
        XCTAssertEqual(half.percentage, 50)
        XCTAssertEqual(half.remainingForMain, 5_000)
        XCTAssertEqual(half.remainingForGold, 10_000)

        let mainReached = StepMetricsEngine.dailyProgress(steps: 10_000, goals: defaultGoals)
        XCTAssertEqual(mainReached.tier, .goalReached)
        XCTAssertEqual(mainReached.mainRatio, 1.0, accuracy: 0.0001)
        XCTAssertEqual(mainReached.goldRatio, 0.0, accuracy: 0.0001)
        XCTAssertEqual(mainReached.percentage, 100)
        XCTAssertEqual(mainReached.remainingForMain, 0)
        XCTAssertEqual(mainReached.remainingForGold, 5_000)

        let midGold = StepMetricsEngine.dailyProgress(steps: 12_500, goals: defaultGoals)
        XCTAssertEqual(midGold.tier, .goalReached)
        XCTAssertEqual(midGold.mainRatio, 1.0, accuracy: 0.0001)
        XCTAssertEqual(midGold.goldRatio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(midGold.percentage, 125)
        XCTAssertEqual(midGold.remainingForMain, 0)
        XCTAssertEqual(midGold.remainingForGold, 2_500)

        let goldReached = StepMetricsEngine.dailyProgress(steps: 15_000, goals: defaultGoals)
        XCTAssertEqual(goldReached.tier, .goldReached)
        XCTAssertEqual(goldReached.mainRatio, 1.0, accuracy: 0.0001)
        XCTAssertEqual(goldReached.goldRatio, 1.0, accuracy: 0.0001)
        XCTAssertEqual(goldReached.percentage, 150)
        XCTAssertEqual(goldReached.remainingForMain, 0)
        XCTAssertEqual(goldReached.remainingForGold, 0)

        let beyondGold = StepMetricsEngine.dailyProgress(steps: 16_500, goals: defaultGoals)
        XCTAssertEqual(beyondGold.tier, .goldReached)
        XCTAssertEqual(beyondGold.mainRatio, 1.0, accuracy: 0.0001)
        XCTAssertEqual(beyondGold.goldRatio, 1.0, accuracy: 0.0001)
        XCTAssertEqual(beyondGold.percentage, 165)
        XCTAssertEqual(beyondGold.remainingForMain, 0)
        XCTAssertEqual(beyondGold.remainingForGold, 0)
    }

    func testWeeklyAverageSuccessRuleAllowsUnderGoalDay() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 18)
        let records = makeRecords([
            ("2026-05-04", 8_000, false),
            ("2026-05-05", 12_000, false),
            ("2026-05-06", 10_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-08", 10_000, false),
            ("2026-05-09", 10_000, false),
            ("2026-05-10", 10_000, false)
        ])

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(summary.weekIdentifier, "2026-W19")
        XCTAssertEqual(summary.weekNumber, 19)
        XCTAssertEqual(summary.totalSteps, 70_000)
        XCTAssertEqual(summary.dailyAverage, 10_000)
        XCTAssertTrue(summary.isWeeklyGoalMet)
        XCTAssertEqual(summary.days.count, 7)
        XCTAssertEqual(summary.days[0].tier, .inProgress)
        XCTAssertEqual(summary.days.map(\.shortLabel), ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"])
    }

    func testWeeklyAverageWithJokerDoesNotAddFakeSteps() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 18)
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 0, true),
            ("2026-05-06", 10_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-08", 10_000, false),
            ("2026-05-09", 10_000, false),
            ("2026-05-10", 10_000, false)
        ])

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            autoJokerKeys: ["2026-05-06"],
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(summary.totalSteps, 60_000)
        XCTAssertEqual(summary.dailyAverage, 10_000)
        XCTAssertTrue(summary.isWeeklyGoalMet)
        XCTAssertTrue(summary.jokerUsedInWeek)
        XCTAssertTrue(summary.days[1].usedJoker)
        XCTAssertTrue(summary.days[2].usedJoker)
    }

    func testDeltaFromPreviousWeekUsesElapsedDaysForCurrentWeek() {
        let wednesday = makeDate(year: 2026, month: 5, day: 13, hour: 14)
        let records = makeRecords([
            ("2026-05-04", 9_000, false),
            ("2026-05-05", 9_000, false),
            ("2026-05-06", 9_000, false),
            ("2026-05-07", 9_000, false),
            ("2026-05-08", 9_000, false),
            ("2026-05-09", 9_000, false),
            ("2026-05-10", 9_000, false),
            ("2026-05-11", 12_000, false),
            ("2026-05-12", 11_000, false),
            ("2026-05-13", 10_000, false)
        ])

        let current = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(current.dailyAverage, 11_000)
        XCTAssertEqual(current.previousWeekAverage, 9_000)
        XCTAssertEqual(current.deltaFromPreviousWeek, 2_000)
        XCTAssertTrue(current.days[2].isToday)
        XCTAssertFalse(current.days[2].isFuture)
        XCTAssertTrue(current.days[3].isFuture)

        let previous = StepMetricsEngine.weekSummary(
            weekOffset: -1,
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(previous.dailyAverage, 9_000)
        XCTAssertEqual(previous.previousWeekAverage, 0)
        XCTAssertEqual(previous.deltaFromPreviousWeek, 9_000)
    }

    func testGoldDaysCountAndBarRatioToGoldClamping() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 20)
        let records = makeRecords([
            ("2026-05-04", 0, false),
            ("2026-05-05", 7_500, false),
            ("2026-05-06", 15_000, false),
            ("2026-05-07", 22_000, false),
            ("2026-05-08", 10_000, false),
            ("2026-05-09", -500, false),
            ("2026-05-10", 14_999, false)
        ])

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(summary.goldDaysCount, 2)
        XCTAssertEqual(summary.days[0].barRatioToGold, 0.0, accuracy: 0.0001)
        XCTAssertEqual(summary.days[1].barRatioToGold, 0.5, accuracy: 0.0001)
        XCTAssertEqual(summary.days[2].barRatioToGold, 1.0, accuracy: 0.0001)
        XCTAssertEqual(summary.days[3].barRatioToGold, 1.0, accuracy: 0.0001)
        XCTAssertEqual(summary.days[4].barRatioToGold, 10_000.0 / 15_000.0, accuracy: 0.0001)
        XCTAssertEqual(summary.days[5].barRatioToGold, 0.0, accuracy: 0.0001)
        XCTAssertLessThan(summary.days[6].barRatioToGold, 1.0)
        XCTAssertEqual(summary.days[6].tier, .goalReached)
    }

    func testBuildSnapshotMatchesMetricsAndStreaks() {
        let wednesday = makeDate(year: 2026, month: 5, day: 13, hour: 15)
        let records = makeRecords([
            ("2026-05-11", 10_000, false),
            ("2026-05-12", 14_000, false),
            ("2026-05-13", 6_000, true)
        ])

        let snapshot = StepMetricsEngine.buildSnapshot(
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(snapshot.dateKey, "2026-05-13")
        XCTAssertEqual(snapshot.todaySteps, 6_000)
        XCTAssertEqual(snapshot.dailyGoal, 10_000)
        XCTAssertEqual(snapshot.goldGoal, 15_000)
        XCTAssertEqual(snapshot.weeklyAverageGoal, 10_000)
        XCTAssertEqual(snapshot.weeklyAverage, 12_000)
        XCTAssertEqual(snapshot.dailyStreak, 2)
        XCTAssertEqual(snapshot.goldStreak, 0)
        XCTAssertEqual(snapshot.activeStreak, .standard(days: 2))
        XCTAssertEqual(snapshot.weeklyStreak, 1)
        XCTAssertEqual(snapshot.jokersRemaining, 0)
        XCTAssertTrue(snapshot.usedJokerToday)
        XCTAssertEqual(snapshot.lastUpdated, wednesday)
    }

    func testBuildSnapshotPopulatesGoldStreak() {
        let wednesday = makeDate(year: 2026, month: 5, day: 13, hour: 15)
        let records = makeRecords([
            ("2026-05-11", 15_500, false),
            ("2026-05-12", 16_000, false),
            ("2026-05-13", 12_000, false)
        ])

        let snapshot = StepMetricsEngine.buildSnapshot(
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(snapshot.dailyStreak, 3)
        XCTAssertEqual(snapshot.goldStreak, 2)
        XCTAssertEqual(snapshot.activeStreak, .gold(days: 2))
        XCTAssertTrue(snapshot.activeStreak.isGold)
        XCTAssertEqual(snapshot.activeStreak.labelText, "Série dorée : 2 jours")
        XCTAssertEqual(snapshot.activeStreak.compactLabelText, "Série dorée 2j")
    }

    func testWidgetSnapshotActiveStreakCases() {
        let baseDate = makeDate(year: 2026, month: 5, day: 13, hour: 15)
        func makeSnapshot(daily: Int, gold: Int) -> WidgetSnapshot {
            WidgetSnapshot(
                dateKey: "2026-05-13",
                todaySteps: 8_000,
                dailyGoal: 10_000,
                goldGoal: 15_000,
                weeklyAverageGoal: 10_000,
                weeklyAverage: 10_000,
                dailyStreak: daily,
                weeklyStreak: 1,
                jokersRemaining: 1,
                usedJokerToday: false,
                goldStreak: gold,
                lastUpdated: baseDate
            )
        }

        let none = makeSnapshot(daily: 0, gold: 0).activeStreak
        XCTAssertEqual(none, .none)
        XCTAssertEqual(none.days, 0)
        XCTAssertFalse(none.isGold)
        XCTAssertNil(none.labelText)
        XCTAssertNil(none.compactLabelText)

        let negative = makeSnapshot(daily: -2, gold: -1).activeStreak
        XCTAssertEqual(negative, .none)

        let standardOne = makeSnapshot(daily: 1, gold: 0).activeStreak
        XCTAssertEqual(standardOne, .standard(days: 1))
        XCTAssertEqual(standardOne.days, 1)
        XCTAssertFalse(standardOne.isGold)
        XCTAssertEqual(standardOne.labelText, "Série : 1 jour")
        XCTAssertEqual(standardOne.compactLabelText, "Série 1j")

        let standardFive = makeSnapshot(daily: 5, gold: 0).activeStreak
        XCTAssertEqual(standardFive, .standard(days: 5))
        XCTAssertEqual(standardFive.days, 5)
        XCTAssertFalse(standardFive.isGold)
        XCTAssertEqual(standardFive.labelText, "Série : 5 jours")
        XCTAssertEqual(standardFive.compactLabelText, "Série 5j")

        let goldOne = makeSnapshot(daily: 1, gold: 1).activeStreak
        XCTAssertEqual(goldOne, .gold(days: 1))
        XCTAssertEqual(goldOne.days, 1)
        XCTAssertTrue(goldOne.isGold)
        XCTAssertEqual(goldOne.labelText, "Série dorée : 1 jour")
        XCTAssertEqual(goldOne.compactLabelText, "Série dorée 1j")

        let standardOverSingleGold = makeSnapshot(daily: 6, gold: 1).activeStreak
        XCTAssertEqual(standardOverSingleGold, .standard(days: 6))
        XCTAssertEqual(standardOverSingleGold.days, 6)
        XCTAssertFalse(standardOverSingleGold.isGold)
        XCTAssertEqual(standardOverSingleGold.labelText, "Série : 6 jours")
        XCTAssertEqual(standardOverSingleGold.compactLabelText, "Série 6j")

        let goldTwoOverDaily = makeSnapshot(daily: 6, gold: 2).activeStreak
        XCTAssertEqual(goldTwoOverDaily, .gold(days: 2))
        XCTAssertEqual(goldTwoOverDaily.days, 2)
        XCTAssertTrue(goldTwoOverDaily.isGold)
        XCTAssertEqual(goldTwoOverDaily.labelText, "Série dorée : 2 jours")
        XCTAssertEqual(goldTwoOverDaily.compactLabelText, "Série dorée 2j")

        let goldManyOverDaily = makeSnapshot(daily: 12, gold: 4).activeStreak
        XCTAssertEqual(goldManyOverDaily, .gold(days: 4))
        XCTAssertEqual(goldManyOverDaily.days, 4)
        XCTAssertTrue(goldManyOverDaily.isGold)
        XCTAssertEqual(goldManyOverDaily.labelText, "Série dorée : 4 jours")
        XCTAssertEqual(goldManyOverDaily.compactLabelText, "Série dorée 4j")
    }

    func testDateKeyWeekDayKeysAroundSpringForwardDST() {
        let expectedWeek = [
            "2026-03-23", "2026-03-24", "2026-03-25",
            "2026-03-26", "2026-03-27", "2026-03-28", "2026-03-29"
        ]
        let expectedNextWeek = [
            "2026-03-30", "2026-03-31", "2026-04-01",
            "2026-04-02", "2026-04-03", "2026-04-04", "2026-04-05"
        ]

        let timestamps = [
            makeDate(year: 2026, month: 3, day: 29, hour: 1, minute: 30),
            makeDate(year: 2026, month: 3, day: 29, hour: 3, minute: 30),
            makeDate(year: 2026, month: 3, day: 29, hour: 23, minute: 30)
        ]

        for ref in timestamps {
            let keys = DateKey.weekDayKeys(weekOffset: 0, referenceDate: ref, calendar: Self.parisCalendar)
            XCTAssertEqual(keys, expectedWeek)
            XCTAssertEqual(Set(keys).count, 7)

            let nextKeys = DateKey.weekDayKeys(weekOffset: 1, referenceDate: ref, calendar: Self.parisCalendar)
            XCTAssertEqual(nextKeys, expectedNextWeek)
        }

        XCTAssertEqual(DateKey.addingDays(1, to: "2026-03-28", calendar: Self.parisCalendar), "2026-03-29")
        XCTAssertEqual(DateKey.addingDays(1, to: "2026-03-29", calendar: Self.parisCalendar), "2026-03-30")
    }

    func testDateKeyWeekDayKeysAroundFallBackDST() {
        let expectedWeek = [
            "2026-10-19", "2026-10-20", "2026-10-21",
            "2026-10-22", "2026-10-23", "2026-10-24", "2026-10-25"
        ]
        let expectedNextWeek = [
            "2026-10-26", "2026-10-27", "2026-10-28",
            "2026-10-29", "2026-10-30", "2026-10-31", "2026-11-01"
        ]

        let timestamps = [
            makeDate(year: 2026, month: 10, day: 25, hour: 1, minute: 30),
            makeDate(year: 2026, month: 10, day: 25, hour: 23, minute: 55)
        ]

        for ref in timestamps {
            let keys = DateKey.weekDayKeys(weekOffset: 0, referenceDate: ref, calendar: Self.parisCalendar)
            XCTAssertEqual(keys, expectedWeek)
            XCTAssertEqual(Set(keys).count, 7)

            let nextKeys = DateKey.weekDayKeys(weekOffset: 1, referenceDate: ref, calendar: Self.parisCalendar)
            XCTAssertEqual(nextKeys, expectedNextWeek)
        }

        XCTAssertEqual(DateKey.addingDays(1, to: "2026-10-25", calendar: Self.parisCalendar), "2026-10-26")
    }

    func testDateKeyRejectsInvalidCalendarDates() {
        XCTAssertNil(DateKey.date(from: "2026-02-29", calendar: Self.parisCalendar))
        XCTAssertNil(DateKey.date(from: "invalid", calendar: Self.parisCalendar))
        let dstDate = DateKey.date(from: "2026-03-29", calendar: Self.parisCalendar)
        XCTAssertNotNil(dstDate)
        XCTAssertEqual(dstDate.map { DateKey.string(from: $0, calendar: Self.parisCalendar) }, "2026-03-29")
    }

    func testWeekSummaryAccumulatesTotalDistanceAndDayMetrics() {
        let wednesday = makeDate(year: 2026, month: 5, day: 13, hour: 15)
        let records: [String: StepDayRecord] = [
            "2026-05-11": StepDayRecord(
                dateKey: "2026-05-11",
                steps: 10_000,
                distanceMeters: 7_450.5,
                floorsAscended: 12
            ),
            "2026-05-12": StepDayRecord(
                dateKey: "2026-05-12",
                steps: 8_200,
                distanceMeters: 6_120.25,
                floorsAscended: 7
            ),
            "2026-05-13": StepDayRecord(
                dateKey: "2026-05-13",
                steps: 5_000,
                distanceMeters: 3_810.75,
                floorsAscended: 4
            ),
            "2026-05-14": StepDayRecord(
                dateKey: "2026-05-14",
                steps: 9_000,
                distanceMeters: 6_500.0,
                floorsAscended: 10
            )
        ]

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(summary.totalDistanceMeters, 17_381.5, accuracy: 0.001)
        XCTAssertEqual(summary.days[0].distanceMeters, 7_450.5, accuracy: 0.001)
        XCTAssertEqual(summary.days[0].floorsAscended, 12)
        XCTAssertEqual(summary.days[1].distanceMeters, 6_120.25, accuracy: 0.001)
        XCTAssertEqual(summary.days[1].floorsAscended, 7)
        XCTAssertEqual(summary.days[2].distanceMeters, 3_810.75, accuracy: 0.001)
        XCTAssertEqual(summary.days[2].floorsAscended, 4)
        XCTAssertTrue(summary.days[2].isToday)
        XCTAssertFalse(summary.days[2].isFuture)
        XCTAssertTrue(summary.days[3].isFuture)
        XCTAssertEqual(summary.days[3].distanceMeters, 0.0, accuracy: 0.001)
        XCTAssertEqual(summary.days[3].floorsAscended, 0)
        XCTAssertTrue(summary.days[4].isFuture)
        XCTAssertEqual(summary.days[4].distanceMeters, 0.0, accuracy: 0.001)
        XCTAssertEqual(summary.days[4].floorsAscended, 0)
    }

    func testIsWithinShortHistoryWindow() {
        let refDate = makeDate(year: 2026, month: 5, day: 14, hour: 12)
        XCTAssertTrue(StepMetricsEngine.isWithinShortHistory("2026-05-14", referenceDate: refDate, calendar: Self.parisCalendar))
        XCTAssertTrue(StepMetricsEngine.isWithinShortHistory("2026-05-08", referenceDate: refDate, calendar: Self.parisCalendar))
        XCTAssertFalse(StepMetricsEngine.isWithinShortHistory("2026-05-07", referenceDate: refDate, calendar: Self.parisCalendar))
        XCTAssertFalse(StepMetricsEngine.isWithinShortHistory("2026-05-15", referenceDate: refDate, calendar: Self.parisCalendar))
        XCTAssertFalse(StepMetricsEngine.isWithinShortHistory("invalid", referenceDate: refDate, calendar: Self.parisCalendar))
    }

    func testBuildSnapshotPopulatesWeeklySummaryAndWeekDays() {
        let wednesday = makeDate(year: 2026, month: 5, day: 13, hour: 15)
        var records: [String: StepDayRecord] = [:]
        for day in 4...10 {
            let key = String(format: "2026-05-%02d", day)
            records[key] = StepDayRecord(dateKey: key, steps: 9_000, distanceMeters: 6_840.0)
        }
        records["2026-05-11"] = StepDayRecord(
            dateKey: "2026-05-11",
            steps: 15_000,
            distanceMeters: 11_400.0,
            usedJoker: false
        )
        records["2026-05-12"] = StepDayRecord(
            dateKey: "2026-05-12",
            steps: 12_000,
            distanceMeters: 9_120.5,
            usedJoker: false
        )
        records["2026-05-13"] = StepDayRecord(
            dateKey: "2026-05-13",
            steps: 6_000,
            distanceMeters: 4_560.25,
            usedJoker: true
        )

        let expectedSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )
        let snapshot = StepMetricsEngine.buildSnapshot(
            records: records,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )

        XCTAssertEqual(snapshot.weekNumber, 20)
        XCTAssertEqual(snapshot.weekRangeLabel, expectedSummary.rangeLabel)
        XCTAssertFalse(snapshot.weekRangeLabel.isEmpty)
        XCTAssertTrue(snapshot.weekRangeLabel.contains("11"))
        XCTAssertTrue(snapshot.weekRangeLabel.contains("17"))
        XCTAssertTrue(snapshot.weekRangeLabel.contains("–"))
        XCTAssertEqual(snapshot.weeklyTotalSteps, 33_000)
        XCTAssertEqual(snapshot.weeklyAverage, 13_500)
        XCTAssertEqual(snapshot.weeklyDistanceMeters, 25_080.75, accuracy: 0.001)
        XCTAssertEqual(snapshot.weeklyGoldDaysCount, 1)
        XCTAssertEqual(snapshot.weeklyPreviousAverage, 9_000)
        XCTAssertEqual(snapshot.weeklyDeltaFromPrevious, 4_500)

        guard snapshot.weekDays.count == 7 else {
            XCTFail("Expected 7 weekDays, got \(snapshot.weekDays.count)")
            return
        }
        XCTAssertEqual(
            snapshot.weekDays.map(\.dateKey),
            ["2026-05-11", "2026-05-12", "2026-05-13", "2026-05-14", "2026-05-15", "2026-05-16", "2026-05-17"]
        )
        XCTAssertEqual(snapshot.weekDays.map(\.shortLabel), ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"])
        XCTAssertEqual(snapshot.weekDays[0].id, "2026-05-11")

        XCTAssertEqual(snapshot.weekDays[0].steps, 15_000)
        XCTAssertEqual(snapshot.weekDays[0].tier, DailyTier.goldReached)
        XCTAssertFalse(snapshot.weekDays[0].usedJoker)
        XCTAssertFalse(snapshot.weekDays[0].isToday)
        XCTAssertFalse(snapshot.weekDays[0].isFuture)
        XCTAssertEqual(snapshot.weekDays[0].barRatioToGold, 1.0, accuracy: 0.0001)

        XCTAssertEqual(snapshot.weekDays[1].steps, 12_000)
        XCTAssertEqual(snapshot.weekDays[1].tier, DailyTier.goalReached)
        XCTAssertFalse(snapshot.weekDays[1].usedJoker)
        XCTAssertFalse(snapshot.weekDays[1].isToday)
        XCTAssertFalse(snapshot.weekDays[1].isFuture)
        XCTAssertEqual(snapshot.weekDays[1].barRatioToGold, 12_000.0 / 15_000.0, accuracy: 0.0001)

        XCTAssertEqual(snapshot.weekDays[2].steps, 6_000)
        XCTAssertEqual(snapshot.weekDays[2].tier, DailyTier.inProgress)
        XCTAssertTrue(snapshot.weekDays[2].usedJoker)
        XCTAssertTrue(snapshot.weekDays[2].isToday)
        XCTAssertFalse(snapshot.weekDays[2].isFuture)
        XCTAssertEqual(snapshot.weekDays[2].barRatioToGold, 6_000.0 / 15_000.0, accuracy: 0.0001)

        for idx in 3...6 {
            XCTAssertEqual(snapshot.weekDays[idx].steps, 0)
            XCTAssertEqual(snapshot.weekDays[idx].tier, DailyTier.inProgress)
            XCTAssertFalse(snapshot.weekDays[idx].usedJoker)
            XCTAssertFalse(snapshot.weekDays[idx].isToday)
            XCTAssertTrue(snapshot.weekDays[idx].isFuture)
            XCTAssertEqual(snapshot.weekDays[idx].barRatioToGold, 0.0, accuracy: 0.0001)
        }
    }

    func testWidgetSnapshotPlaceholderHasSevenWeekDaysAndOneToday() {
        let placeholder = WidgetSnapshot.placeholder

        XCTAssertEqual(placeholder.weekDays.count, 7)
        XCTAssertEqual(placeholder.weekDays.map(\.shortLabel), ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"])
        let todayDays = placeholder.weekDays.filter { $0.isToday }
        XCTAssertEqual(todayDays.count, 1)
        XCTAssertEqual(todayDays.first?.dateKey, placeholder.dateKey)
        XCTAssertEqual(todayDays.first?.steps, 7_600)
        XCTAssertFalse(todayDays.first?.isFuture ?? true)

        XCTAssertEqual(placeholder.todaySteps, 7_600)
        XCTAssertEqual(placeholder.dailyGoal, 10_000)
        XCTAssertEqual(placeholder.goldGoal, 15_000)
        XCTAssertEqual(placeholder.weeklyAverageGoal, 10_000)
        XCTAssertEqual(placeholder.dailyStreak, 12)
        XCTAssertEqual(placeholder.weeklyStreak, 2)
        XCTAssertEqual(placeholder.jokersRemaining, 1)
        XCTAssertFalse(placeholder.usedJokerToday)
        XCTAssertEqual(placeholder.goldStreak, 0)

        XCTAssertGreaterThan(placeholder.weekNumber, 0)
        XCTAssertFalse(placeholder.weekRangeLabel.isEmpty)
        XCTAssertEqual(placeholder.weeklyTotalSteps, placeholder.weekDays.reduce(0) { $0 + $1.steps })
        XCTAssertEqual(
            placeholder.weeklyDistanceMeters,
            Double(placeholder.weeklyTotalSteps) * 0.76,
            accuracy: 0.01
        )
        XCTAssertEqual(
            placeholder.weeklyGoldDaysCount,
            placeholder.weekDays.filter { $0.tier == DailyTier.goldReached }.count
        )
        XCTAssertEqual(
            placeholder.weeklyDeltaFromPrevious,
            placeholder.weeklyAverage - placeholder.weeklyPreviousAverage
        )
        XCTAssertTrue(placeholder.weekDays.filter { $0.isFuture }.allSatisfy { $0.steps == 0 })
    }

    func testWeeklyAverageExcludesManualOrAutoJokerWithNonZeroSteps() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 18)

        let manualRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, true)
        ])
        let manualSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: manualRecords,
            goals: defaultGoals,
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(manualSummary.totalSteps, 62_600)
        XCTAssertEqual(manualSummary.dailyAverage, 10_200)
        XCTAssertTrue(manualSummary.isWeeklyGoalMet)
        XCTAssertTrue(manualSummary.jokerUsedInWeek)
        XCTAssertTrue(manualSummary.days[6].usedJoker)

        let autoRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, false)
        ])
        let autoSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: autoRecords,
            goals: defaultGoals,
            autoJokerKeys: ["2026-05-10"],
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(autoSummary.totalSteps, 62_600)
        XCTAssertEqual(autoSummary.dailyAverage, 10_200)
        XCTAssertTrue(autoSummary.isWeeklyGoalMet)
        XCTAssertTrue(autoSummary.jokerUsedInWeek)
        XCTAssertTrue(autoSummary.days[6].usedJoker)
    }

    func testWeeklyAverageStillFailsWhenRemainingDaysAreBelowGoal() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 18)
        let records = makeRecords([
            ("2026-05-04", 9_200, false),
            ("2026-05-05", 9_200, false),
            ("2026-05-06", 9_200, false),
            ("2026-05-07", 9_200, false),
            ("2026-05-08", 9_200, false),
            ("2026-05-09", 9_200, false),
            ("2026-05-10", 1_000, true)
        ])

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(summary.totalSteps, 56_200)
        XCTAssertEqual(summary.dailyAverage, 9_200)
        XCTAssertFalse(summary.isWeeklyGoalMet)
    }

    func testPreviousWeekAverageAndDeltaExcludeJokerDayInPreviousWeek() {
        let wednesday = makeDate(year: 2026, month: 5, day: 13, hour: 14)

        let manualRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, true),
            ("2026-05-11", 11_000, false),
            ("2026-05-12", 11_000, false),
            ("2026-05-13", 11_000, false)
        ])
        let manualSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: manualRecords,
            goals: defaultGoals,
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(manualSummary.dailyAverage, 11_000)
        XCTAssertEqual(manualSummary.previousWeekAverage, 10_200)
        XCTAssertEqual(manualSummary.deltaFromPreviousWeek, 800)

        let autoRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, false),
            ("2026-05-11", 11_000, false),
            ("2026-05-12", 11_000, false),
            ("2026-05-13", 11_000, false)
        ])
        let autoSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: autoRecords,
            goals: defaultGoals,
            autoJokerKeys: ["2026-05-10"],
            referenceDate: wednesday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(autoSummary.dailyAverage, 11_000)
        XCTAssertEqual(autoSummary.previousWeekAverage, 10_200)
        XCTAssertEqual(autoSummary.deltaFromPreviousWeek, 800)
    }

    func testGoalReachedDayWithUsedJokerIsNotExcludedFromWeeklyAverage() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 18)
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 10_000, false),
            ("2026-05-06", 10_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-08", 10_000, false),
            ("2026-05-09", 10_000, false),
            ("2026-05-10", 12_000, true)
        ])

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(summary.totalSteps, 72_000)
        XCTAssertEqual(summary.dailyAverage, 10_285)
        XCTAssertTrue(summary.isWeeklyGoalMet)
    }

    func testSingleElapsedJokerDayInCurrentWeekReturnsZeroAverageWithoutCrash() {
        let monday = makeDate(year: 2026, month: 5, day: 11, hour: 15)
        let records = makeRecords([
            ("2026-05-11", 3_000, true)
        ])

        let summary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: monday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(summary.totalSteps, 3_000)
        XCTAssertEqual(summary.dailyAverage, 0)
        XCTAssertFalse(summary.isWeeklyGoalMet)
    }

    func testZeroWeeklyJokerLimitDisablesJokerExclusion() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 18)
        let noJokerGoals = UserGoals(
            dailyGoal: 10_000,
            goldGoal: 15_000,
            weeklyAverageGoal: 10_000,
            weeklyJokerLimit: 0
        )
        let manualRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, true)
        ])
        let manualSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: manualRecords,
            goals: noJokerGoals,
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(manualSummary.totalSteps, 62_600)
        XCTAssertEqual(manualSummary.dailyAverage, 8_942)
        XCTAssertFalse(manualSummary.isWeeklyGoalMet)

        let autoRecords = makeRecords([
            ("2026-05-04", 10_200, false),
            ("2026-05-05", 10_200, false),
            ("2026-05-06", 10_200, false),
            ("2026-05-07", 10_200, false),
            ("2026-05-08", 10_200, false),
            ("2026-05-09", 10_200, false),
            ("2026-05-10", 1_400, false)
        ])
        let autoSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: autoRecords,
            goals: noJokerGoals,
            autoJokerKeys: ["2026-05-10"],
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(autoSummary.totalSteps, 62_600)
        XCTAssertEqual(autoSummary.dailyAverage, 8_942)
        XCTAssertFalse(autoSummary.isWeeklyGoalMet)
    }

    func testManualJokerTakesPriorityOverAutoJokerWithinWeeklyLimit() {
        let sunday = makeDate(year: 2026, month: 5, day: 10, hour: 18)
        let records = makeRecords([
            ("2026-05-04", 10_000, false),
            ("2026-05-05", 0, true),
            ("2026-05-06", 4_000, false),
            ("2026-05-07", 10_000, false),
            ("2026-05-08", 10_000, false),
            ("2026-05-09", 10_000, false),
            ("2026-05-10", 10_000, false)
        ])

        let oneJokerSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: defaultGoals,
            autoJokerKeys: ["2026-05-06"],
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(oneJokerSummary.totalSteps, 54_000)
        XCTAssertEqual(oneJokerSummary.dailyAverage, 9_000)
        XCTAssertFalse(oneJokerSummary.isWeeklyGoalMet)

        let twoJokerGoals = UserGoals(
            dailyGoal: 10_000,
            goldGoal: 15_000,
            weeklyAverageGoal: 10_000,
            weeklyJokerLimit: 2
        )
        let twoJokerSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: records,
            goals: twoJokerGoals,
            autoJokerKeys: ["2026-05-06"],
            referenceDate: sunday,
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(twoJokerSummary.totalSteps, 54_000)
        XCTAssertEqual(twoJokerSummary.dailyAverage, 10_000)
        XCTAssertTrue(twoJokerSummary.isWeeklyGoalMet)
    }
}

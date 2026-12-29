import XCTest
@testable import Steps

final class CalendarMonthEngineTests: XCTestCase {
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

    private func makeRecord(
        _ key: String,
        steps: Int,
        distanceMeters: Double = 0,
        floorsAscended: Int = 0,
        usedJoker: Bool = false
    ) -> StepDayRecord {
        StepDayRecord(
            dateKey: key,
            steps: steps,
            distanceMeters: distanceMeters,
            floorsAscended: floorsAscended,
            usedJoker: usedJoker
        )
    }

    private func cellsByKey(from summary: CalendarMonthSummary) -> [String: CalendarDayCell] {
        var result: [String: CalendarDayCell] = [:]
        for week in summary.weeks {
            for cell in week where cell.isInMonth {
                if let key = cell.dateKey {
                    result[key] = cell
                }
            }
        }
        return result
    }

    func testGridAlignmentAndLeapYears() {
        let dec2026 = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 12, day: 29),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(dec2026.monthOffset, 0)
        XCTAssertEqual(dec2026.year, 2026)
        XCTAssertEqual(dec2026.month, 12)
        XCTAssertEqual(dec2026.monthTitle, "Décembre 2026")
        XCTAssertEqual(dec2026.weeks.count, 5)
        XCTAssertTrue(dec2026.weeks.allSatisfy { $0.count == 7 })

        let decFlat = dec2026.weeks.flatMap { $0 }
        let decLeading = decFlat.prefix { !$0.isInMonth }
        XCTAssertEqual(decLeading.count, 1)
        XCTAssertEqual(decLeading.first?.id, "pad-leading-0")
        XCTAssertNil(decLeading.first?.dateKey)
        XCTAssertNil(decLeading.first?.dayNumber)
        XCTAssertEqual(decLeading.first?.weekdayIndex, 0)
        XCTAssertEqual(decLeading.first?.status, .empty)
        XCTAssertEqual(decFlat.filter { $0.isInMonth }.count, 31)

        let decTrailing = decFlat.reversed().prefix { !$0.isInMonth }.reversed()
        XCTAssertEqual(decTrailing.count, 3)
        XCTAssertEqual(decTrailing.map(\.id), ["pad-trailing-0", "pad-trailing-1", "pad-trailing-2"])
        XCTAssertEqual(decTrailing.map(\.weekdayIndex), [4, 5, 6])

        let feb2024 = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2024, month: 2, day: 15),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(feb2024.monthTitle, "Février 2024")
        XCTAssertEqual(feb2024.weeks.count, 5)
        XCTAssertTrue(feb2024.weeks.allSatisfy { $0.count == 7 })
        XCTAssertEqual(feb2024.weeks.flatMap { $0 }.filter { $0.isInMonth }.count, 29)
        XCTAssertEqual(feb2024.weeks.flatMap { $0 }.prefix { !$0.isInMonth }.count, 3)

        let feb2026 = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 2, day: 10),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(feb2026.monthTitle, "Février 2026")
        XCTAssertEqual(feb2026.weeks.count, 5)
        XCTAssertTrue(feb2026.weeks.allSatisfy { $0.count == 7 })
        XCTAssertEqual(feb2026.weeks.flatMap { $0 }.filter { $0.isInMonth }.count, 28)
        XCTAssertEqual(feb2026.weeks.flatMap { $0 }.prefix { !$0.isInMonth }.count, 6)

        let feb2021 = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2021, month: 2, day: 10),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(feb2021.weeks.count, 4)
        XCTAssertTrue(feb2021.weeks.allSatisfy { $0.count == 7 })
        XCTAssertEqual(feb2021.weeks.flatMap { $0 }.filter { !$0.isInMonth }.count, 0)
    }

    func testEmptyRecordsProduceEmptyPastCellsAndZeroStats() {
        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 12, day: 10),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        for day in 1...10 {
            let key = String(format: "2026-12-%02d", day)
            XCTAssertEqual(byKey[key]?.status, .empty)
            XCTAssertEqual(byKey[key]?.isToday, day == 10)
            XCTAssertEqual(byKey[key]?.isJokerSaved, false)
            XCTAssertEqual(byKey[key]?.streakLinkLeading, false)
            XCTAssertEqual(byKey[key]?.streakLinkTrailing, false)
            XCTAssertEqual(byKey[key]?.goldStreakLinkLeading, false)
            XCTAssertEqual(byKey[key]?.goldStreakLinkTrailing, false)
            XCTAssertEqual(byKey[key]?.leadingLinkKind, CalendarStreakLinkKind.none)
            XCTAssertEqual(byKey[key]?.trailingLinkKind, CalendarStreakLinkKind.none)
        }
        for day in 11...31 {
            let key = String(format: "2026-12-%02d", day)
            XCTAssertEqual(byKey[key]?.status, .future)
            XCTAssertEqual(byKey[key]?.isToday, false)
        }

        XCTAssertEqual(summary.goalDaysCount, 0)
        XCTAssertEqual(summary.standardGoalDaysCount, 0)
        XCTAssertEqual(summary.goldDaysCount, 0)
        XCTAssertEqual(summary.jokerDaysCount, 0)
        XCTAssertEqual(summary.bestStreakInMonth, 0)
        XCTAssertEqual(summary.bestGoldStreakInMonth, 0)
        XCTAssertEqual(summary.totalSteps, 0)
        XCTAssertEqual(summary.totalDistanceMeters, 0)
        XCTAssertEqual(summary.elapsedDaysCount, 10)
        XCTAssertEqual(summary.dailyAverage, 0)
    }

    func testDayStatusesAndGoalOverridesManualJokerFlag() {
        let records: [String: StepDayRecord] = [
            // Mon W19: goal reached with usedJoker == true -> goal overrides joker.
            "2026-05-04": makeRecord("2026-05-04", steps: 10_500, usedJoker: true),
            // Tue W19: gold reached with usedJoker == true -> gold overrides joker.
            "2026-05-05": makeRecord("2026-05-05", steps: 15_200, usedJoker: true),
            // Wed W19: 0 steps; reservedManualByWeek already counts Mon/Tue flags, so no auto-joker fires -> empty.
            "2026-05-06": makeRecord("2026-05-06", steps: 0),
            // Thu W19: missed with steps > 0.
            "2026-05-07": makeRecord("2026-05-07", steps: 4_200),
            // Mon W20: manual joker on missed day.
            "2026-05-11": makeRecord("2026-05-11", steps: 3_000, usedJoker: true),
            // Tue W20: second manual joker in W20 exceeds weeklyJokerLimit (1) -> missed.
            "2026-05-12": makeRecord("2026-05-12", steps: 2_500, usedJoker: true),
            // Mon W21: goal reached to prime auto-joker on Tue W21.
            "2026-05-18": makeRecord("2026-05-18", steps: 11_000),
            // Tue W21: auto-joker saves streak.
            "2026-05-19": makeRecord("2026-05-19", steps: 6_100),
            // Wed W21 (today): in progress with steps > 0, no manual joker.
            "2026-05-20": makeRecord("2026-05-20", steps: 3_400),
            // Thu W21 (future): must be masked to .future with zeroed values.
            "2026-05-21": makeRecord("2026-05-21", steps: 18_000, distanceMeters: 14_000, floorsAscended: 12)
        ]

        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 5, day: 20),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        XCTAssertEqual(byKey["2026-05-04"]?.status, .goalReached)
        XCTAssertEqual(byKey["2026-05-04"]?.isJokerSaved, false)
        XCTAssertEqual(byKey["2026-05-04"]?.isAutoJoker, false)
        XCTAssertEqual(byKey["2026-05-04"]?.status.isStreakParticipating, true)

        XCTAssertEqual(byKey["2026-05-05"]?.status, .goldReached)
        XCTAssertEqual(byKey["2026-05-05"]?.isJokerSaved, false)
        XCTAssertEqual(byKey["2026-05-05"]?.isAutoJoker, false)
        XCTAssertEqual(byKey["2026-05-05"]?.status.isStreakParticipating, true)

        XCTAssertEqual(byKey["2026-05-06"]?.status, .empty)
        XCTAssertEqual(byKey["2026-05-06"]?.status.isStreakParticipating, false)

        XCTAssertEqual(byKey["2026-05-07"]?.status, .missed)
        XCTAssertEqual(byKey["2026-05-07"]?.status.isStreakParticipating, false)

        XCTAssertEqual(byKey["2026-05-11"]?.status, .jokerSaved)
        XCTAssertEqual(byKey["2026-05-11"]?.isJokerSaved, true)
        XCTAssertEqual(byKey["2026-05-11"]?.isAutoJoker, false)
        XCTAssertEqual(byKey["2026-05-11"]?.status.isStreakParticipating, true)

        XCTAssertEqual(byKey["2026-05-12"]?.status, .missed)
        XCTAssertEqual(byKey["2026-05-12"]?.isJokerSaved, false)

        XCTAssertEqual(byKey["2026-05-19"]?.status, .jokerSaved)
        XCTAssertEqual(byKey["2026-05-19"]?.isJokerSaved, true)
        XCTAssertEqual(byKey["2026-05-19"]?.isAutoJoker, true)

        XCTAssertEqual(byKey["2026-05-20"]?.status, .missed)
        XCTAssertEqual(byKey["2026-05-20"]?.isToday, true)
        XCTAssertEqual(byKey["2026-05-20"]?.isJokerSaved, false)

        XCTAssertEqual(byKey["2026-05-21"]?.status, .future)
        XCTAssertEqual(byKey["2026-05-21"]?.steps, 0)
        XCTAssertEqual(byKey["2026-05-21"]?.distanceMeters, 0)
        XCTAssertEqual(byKey["2026-05-21"]?.floorsAscended, 0)
        XCTAssertEqual(byKey["2026-05-21"]?.status.isStreakParticipating, false)
    }

    func testManualJokerOnTodayWithPriorStreakLinksLeading() {
        let records: [String: StepDayRecord] = [
            "2026-05-04": makeRecord("2026-05-04", steps: 10_500),
            "2026-05-05": makeRecord("2026-05-05", steps: 2_000, usedJoker: true)
        ]

        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 5, day: 5),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        XCTAssertEqual(byKey["2026-05-05"]?.status, .jokerSaved)
        XCTAssertEqual(byKey["2026-05-05"]?.isToday, true)
        XCTAssertEqual(byKey["2026-05-05"]?.isAutoJoker, false)
        XCTAssertEqual(byKey["2026-05-05"]?.streakLinkLeading, true)
        XCTAssertEqual(byKey["2026-05-05"]?.connectsLeadingInRow, true)
        XCTAssertEqual(byKey["2026-05-04"]?.streakLinkTrailing, true)
        XCTAssertEqual(byKey["2026-05-04"]?.connectsTrailingInRow, true)
    }

    func testStreakLinksForIsolatedConsecutiveManualJokerWithoutPriorStreakAndBreak() {
        let records: [String: StepDayRecord] = [
            // Isolated goal day (Mon May 4)
            "2026-05-04": makeRecord("2026-05-04", steps: 10_200),
            // Tue May 5: auto-joker (links Mon->Tue), Wed May 6: missed (breaks streak).
            "2026-05-05": makeRecord("2026-05-05", steps: 4_000),
            "2026-05-06": makeRecord("2026-05-06", steps: 3_500),
            // Mon May 11: manual joker with NO prior streak -> .jokerSaved, must NOT link to Tue May 12.
            "2026-05-11": makeRecord("2026-05-11", steps: 1_800, usedJoker: true),
            "2026-05-12": makeRecord("2026-05-12", steps: 12_000),
            // Wed May 13: gold, isolated from Thu May 14 missed.
            "2026-05-13": makeRecord("2026-05-13", steps: 15_500),
            "2026-05-14": makeRecord("2026-05-14", steps: 4_000),
            // Mon May 18: isolated goal day (Sun May 17 empty, Tue May 19 empty).
            "2026-05-18": makeRecord("2026-05-18", steps: 10_000),
            "2026-05-19": makeRecord("2026-05-19", steps: 2_000),
            "2026-05-20": makeRecord("2026-05-20", steps: 1_000)
        ]

        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 5, day: 21),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        // May 11 manual joker with no prior streak stays unlinked.
        XCTAssertEqual(byKey["2026-05-11"]?.status, .jokerSaved)
        XCTAssertEqual(byKey["2026-05-11"]?.isAutoJoker, false)
        XCTAssertEqual(byKey["2026-05-11"]?.streakLinkLeading, false)
        XCTAssertEqual(byKey["2026-05-11"]?.streakLinkTrailing, false)
        XCTAssertEqual(byKey["2026-05-12"]?.streakLinkLeading, false)

        // May 12 (goal) <-> May 13 (gold) are linked; May 14 (missed) breaks the streak.
        XCTAssertEqual(byKey["2026-05-12"]?.streakLinkTrailing, true)
        XCTAssertEqual(byKey["2026-05-13"]?.streakLinkLeading, true)
        XCTAssertEqual(byKey["2026-05-13"]?.streakLinkTrailing, false)
        XCTAssertEqual(byKey["2026-05-14"]?.status, .missed)
        XCTAssertEqual(byKey["2026-05-14"]?.streakLinkLeading, false)

        // Mon May 4 -> Tue May 5 (auto-joker) linked, Wed May 6 missed breaks.
        XCTAssertEqual(byKey["2026-05-04"]?.streakLinkLeading, false)
        XCTAssertEqual(byKey["2026-05-04"]?.streakLinkTrailing, true)
        XCTAssertEqual(byKey["2026-05-05"]?.status, .jokerSaved)
        XCTAssertEqual(byKey["2026-05-05"]?.isAutoJoker, true)
        XCTAssertEqual(byKey["2026-05-05"]?.streakLinkLeading, true)
        XCTAssertEqual(byKey["2026-05-05"]?.streakLinkTrailing, false)
        XCTAssertEqual(byKey["2026-05-06"]?.status, .missed)
        XCTAssertEqual(byKey["2026-05-06"]?.streakLinkLeading, false)

        // Mon May 18 -> Tue May 19 (auto-joker) -> Wed May 20 missed.
        XCTAssertEqual(byKey["2026-05-19"]?.isAutoJoker, true)
        XCTAssertEqual(byKey["2026-05-20"]?.status, .missed)
        XCTAssertEqual(byKey["2026-05-20"]?.streakLinkLeading, false)
        XCTAssertEqual(byKey["2026-05-20"]?.streakLinkTrailing, false)

        // Truly isolated goal day check.
        let isolated = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: ["2026-05-04": makeRecord("2026-05-04", steps: 10_000)],
            goals: UserGoals(dailyGoal: 10_000, goldGoal: 15_000, weeklyAverageGoal: 10_000, weeklyJokerLimit: 0),
            referenceDate: makeDate(year: 2026, month: 5, day: 10),
            calendar: Self.parisCalendar
        )
        let isolatedCell = cellsByKey(from: isolated)["2026-05-04"]
        XCTAssertEqual(isolatedCell?.status, .goalReached)
        XCTAssertEqual(isolatedCell?.streakLinkLeading, false)
        XCTAssertEqual(isolatedCell?.streakLinkTrailing, false)
        XCTAssertEqual(isolatedCell?.connectsLeadingInRow, false)
        XCTAssertEqual(isolatedCell?.connectsTrailingInRow, false)
    }

    func testRowWrapAndMonthBoundaryLinks() {
        // Nov 30, 2026 is Monday; Dec 1, 2026 is Tuesday.
        // Dec 6, 2026 is Sunday; Dec 7, 2026 is Monday.
        // May 31, 2026 is Sunday; Jun 1, 2026 is Monday.
        let records: [String: StepDayRecord] = [
            "2026-05-31": makeRecord("2026-05-31", steps: 11_000),
            "2026-06-01": makeRecord("2026-06-01", steps: 11_500),
            "2026-11-30": makeRecord("2026-11-30", steps: 10_800),
            "2026-12-01": makeRecord("2026-12-01", steps: 12_100),
            "2026-12-05": makeRecord("2026-12-05", steps: 10_400),
            "2026-12-06": makeRecord("2026-12-06", steps: 10_900),
            "2026-12-07": makeRecord("2026-12-07", steps: 15_400)
        ]

        let maySummary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 5, day: 31),
            calendar: Self.parisCalendar
        )
        // Use referenceDate in June so June 1 is not future.
        let mayFromJune = CalendarMonthEngine.monthCalendar(
            monthOffset: -1,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 6, day: 2),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(maySummary.monthTitle, "Mai 2026")
        let may31 = cellsByKey(from: mayFromJune)["2026-05-31"]
        XCTAssertEqual(may31?.weekdayIndex, 6)
        XCTAssertEqual(may31?.streakLinkTrailing, true)
        XCTAssertEqual(may31?.connectsTrailingInRow, false)
        XCTAssertEqual(may31?.wrapsToNextRow, true)

        let juneSummary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 6, day: 2),
            calendar: Self.parisCalendar
        )
        let june1 = cellsByKey(from: juneSummary)["2026-06-01"]
        XCTAssertEqual(june1?.weekdayIndex, 0)
        XCTAssertEqual(june1?.streakLinkLeading, true)
        XCTAssertEqual(june1?.connectsLeadingInRow, false)
        XCTAssertEqual(june1?.wrapsFromPreviousRow, true)

        let novSummary = CalendarMonthEngine.monthCalendar(
            monthOffset: -1,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 12, day: 10),
            calendar: Self.parisCalendar
        )
        let nov30 = cellsByKey(from: novSummary)["2026-11-30"]
        XCTAssertEqual(nov30?.weekdayIndex, 0)
        XCTAssertEqual(nov30?.streakLinkTrailing, true)
        XCTAssertEqual(nov30?.connectsTrailingInRow, false)
        XCTAssertEqual(nov30?.wrapsToNextRow, false)

        let decSummary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 12, day: 10),
            calendar: Self.parisCalendar
        )
        let decByKey = cellsByKey(from: decSummary)
        let dec1 = decByKey["2026-12-01"]
        XCTAssertEqual(dec1?.weekdayIndex, 1)
        XCTAssertEqual(dec1?.streakLinkLeading, true)
        XCTAssertEqual(dec1?.connectsLeadingInRow, false)
        XCTAssertEqual(dec1?.wrapsFromPreviousRow, false)

        let dec6 = decByKey["2026-12-06"]
        XCTAssertEqual(dec6?.weekdayIndex, 6)
        XCTAssertEqual(dec6?.streakLinkLeading, true)
        XCTAssertEqual(dec6?.connectsLeadingInRow, true)
        XCTAssertEqual(dec6?.streakLinkTrailing, true)
        XCTAssertEqual(dec6?.connectsTrailingInRow, false)
        XCTAssertEqual(dec6?.wrapsToNextRow, true)

        let dec7 = decByKey["2026-12-07"]
        XCTAssertEqual(dec7?.weekdayIndex, 0)
        XCTAssertEqual(dec7?.streakLinkLeading, true)
        XCTAssertEqual(dec7?.connectsLeadingInRow, false)
        XCTAssertEqual(dec7?.wrapsFromPreviousRow, true)
    }

    func testMonthOffsetNavigationFromDay31NeverSkipsFebruary() {
        let feb2026 = CalendarMonthEngine.monthCalendar(
            monthOffset: -1,
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 3, day: 31),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(feb2026.year, 2026)
        XCTAssertEqual(feb2026.month, 2)
        XCTAssertEqual(feb2026.monthTitle, "Février 2026")
        XCTAssertEqual(feb2026.weeks.flatMap { $0 }.filter { $0.isInMonth }.count, 28)

        let feb2024 = CalendarMonthEngine.monthCalendar(
            monthOffset: -1,
            records: [:],
            goals: defaultGoals,
            referenceDate: makeDate(year: 2024, month: 3, day: 31),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(feb2024.year, 2024)
        XCTAssertEqual(feb2024.month, 2)
        XCTAssertEqual(feb2024.monthTitle, "Février 2024")
        XCTAssertEqual(feb2024.weeks.flatMap { $0 }.filter { $0.isInMonth }.count, 29)
    }

    func testAutoJokerParityWithStreakCalculatorAcrossWeeksAndManualFlags() {
        let referenceDate = makeDate(year: 2026, month: 12, day: 29)
        let records: [String: StepDayRecord] = [
            // W48 (Nov 23–29): auto-joker on Thu Nov 26.
            "2026-11-23": makeRecord("2026-11-23", steps: 10_500),
            "2026-11-24": makeRecord("2026-11-24", steps: 11_200),
            "2026-11-25": makeRecord("2026-11-25", steps: 15_100),
            "2026-11-26": makeRecord("2026-11-26", steps: 5_000),
            "2026-11-27": makeRecord("2026-11-27", steps: 10_900),
            // W49 (Nov 30–Dec 6): manual joker on Thu Dec 3 reserves W49 slot, so Tue Dec 1 miss is NOT auto-jokered.
            "2026-11-30": makeRecord("2026-11-30", steps: 10_400),
            "2026-12-01": makeRecord("2026-12-01", steps: 4_800),
            "2026-12-02": makeRecord("2026-12-02", steps: 10_200),
            "2026-12-03": makeRecord("2026-12-03", steps: 2_200, usedJoker: true),
            "2026-12-04": makeRecord("2026-12-04", steps: 11_000),
            // W50 (Dec 7–13): manual joker on a goal-reached day still reserves W50 in StreakCalculator.
            "2026-12-07": makeRecord("2026-12-07", steps: 10_800, usedJoker: true),
            "2026-12-08": makeRecord("2026-12-08", steps: 5_500),
            "2026-12-09": makeRecord("2026-12-09", steps: 10_600),
            // W51 -> W52 Sun/Mon boundary: Dec 20 uses W51 auto-joker, Dec 21 uses W52 auto-joker.
            "2026-12-19": makeRecord("2026-12-19", steps: 12_000),
            "2026-12-20": makeRecord("2026-12-20", steps: 3_000),
            "2026-12-21": makeRecord("2026-12-21", steps: 3_000),
            "2026-12-22": makeRecord("2026-12-22", steps: 10_500),
            // Future record ignored by both engines.
            "2026-12-30": makeRecord("2026-12-30", steps: 16_000)
        ]

        let report = StreakCalculator.compute(
            records: records,
            goals: defaultGoals,
            referenceDate: referenceDate,
            calendar: Self.parisCalendar
        )
        let novSummary = CalendarMonthEngine.monthCalendar(
            monthOffset: -1,
            records: records,
            goals: defaultGoals,
            referenceDate: referenceDate,
            calendar: Self.parisCalendar
        )
        let decSummary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: referenceDate,
            calendar: Self.parisCalendar
        )

        var engineAutoJokerKeys: Set<String> = []
        for cell in (novSummary.weeks + decSummary.weeks).flatMap({ $0 }) where cell.isAutoJoker {
            if let key = cell.dateKey {
                engineAutoJokerKeys.insert(key)
            }
        }

        XCTAssertEqual(engineAutoJokerKeys, report.autoAppliedJokerDateKeys)
        XCTAssertEqual(engineAutoJokerKeys, ["2026-11-26", "2026-12-20", "2026-12-21"])
    }

    func testMonthKPIAggregatesBestStreakAndDistanceSanitization() {
        let records: [String: StepDayRecord] = [
            "2026-06-01": makeRecord("2026-06-01", steps: 10_000, distanceMeters: 7_500, floorsAscended: 8),
            "2026-06-02": makeRecord("2026-06-02", steps: 15_500, distanceMeters: .nan, floorsAscended: -3),
            // Auto-joker bridges Jun 2 -> Jun 4 without incrementing bestStreakInMonth.
            "2026-06-03": makeRecord("2026-06-03", steps: 4_000, distanceMeters: -500, floorsAscended: 2),
            "2026-06-04": makeRecord("2026-06-04", steps: 12_000, distanceMeters: .infinity, floorsAscended: 10),
            // Second miss in W23 breaks streak.
            "2026-06-05": makeRecord("2026-06-05", steps: 3_000, distanceMeters: 2_200, floorsAscended: 1),
            // Jun 6 (today): gold day.
            "2026-06-06": makeRecord("2026-06-06", steps: 16_000, distanceMeters: 12_300, floorsAscended: 15),
            // Future record excluded from all totals.
            "2026-06-07": makeRecord("2026-06-07", steps: 20_000, distanceMeters: 15_000, floorsAscended: 20)
        ]

        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 6, day: 6),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        XCTAssertEqual(summary.standardGoalDaysCount, 2)
        XCTAssertEqual(summary.goldDaysCount, 2)
        XCTAssertEqual(summary.goalDaysCount, 4)
        XCTAssertEqual(summary.jokerDaysCount, 1)
        // Jun 1 (+1), Jun 2 (+1), Jun 3 joker (+0), Jun 4 (+1) = 3; Jun 5 resets; Jun 6 = 1.
        XCTAssertEqual(summary.bestStreakInMonth, 3)
        XCTAssertEqual(summary.totalSteps, 60_500)
        XCTAssertEqual(summary.totalDistanceMeters, 22_000, accuracy: 0.001)
        XCTAssertEqual(summary.elapsedDaysCount, 6)
        XCTAssertEqual(summary.dailyAverage, 60_500 / 6)
        XCTAssertEqual(byKey["2026-06-02"]?.distanceMeters, 0)
        XCTAssertEqual(byKey["2026-06-02"]?.floorsAscended, 0)
        XCTAssertEqual(byKey["2026-06-03"]?.distanceMeters, 0)
        XCTAssertEqual(byKey["2026-06-04"]?.distanceMeters, 0)

        let futureMonth = CalendarMonthEngine.monthCalendar(
            monthOffset: 1,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 6, day: 6),
            calendar: Self.parisCalendar
        )
        XCTAssertEqual(futureMonth.elapsedDaysCount, 0)
        XCTAssertEqual(futureMonth.dailyAverage, 0)
        XCTAssertEqual(futureMonth.totalSteps, 0)
        XCTAssertEqual(futureMonth.totalDistanceMeters, 0)
        XCTAssertEqual(futureMonth.goalDaysCount, 0)
        XCTAssertEqual(futureMonth.bestStreakInMonth, 0)
        XCTAssertEqual(futureMonth.bestGoldStreakInMonth, 0)
        XCTAssertTrue(futureMonth.weeks.flatMap { $0 }.filter { $0.isInMonth }.allSatisfy { $0.status == .future })
    }

    func testConsecutiveGoldDaysAndMixedSeamLinkKinds() {
        let records: [String: StepDayRecord] = [
            // Mon W19 (green) -> Tue (gold) -> Wed (gold) -> Thu (green)
            "2026-05-04": makeRecord("2026-05-04", steps: 12_000),
            "2026-05-05": makeRecord("2026-05-05", steps: 15_500),
            "2026-05-06": makeRecord("2026-05-06", steps: 16_000),
            "2026-05-07": makeRecord("2026-05-07", steps: 11_000)
        ]

        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 5, day: 7),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        let mon = byKey["2026-05-04"]
        XCTAssertEqual(mon?.goldStreakLinkLeading, false)
        XCTAssertEqual(mon?.goldStreakLinkTrailing, false)
        XCTAssertEqual(mon?.leadingLinkKind, CalendarStreakLinkKind.none)
        XCTAssertEqual(mon?.trailingLinkKind, .normal)

        let tue = byKey["2026-05-05"]
        XCTAssertEqual(tue?.goldStreakLinkLeading, false)
        XCTAssertEqual(tue?.goldStreakLinkTrailing, true)
        XCTAssertEqual(tue?.leadingLinkKind, .normal)
        XCTAssertEqual(tue?.trailingLinkKind, .gold)

        let wed = byKey["2026-05-06"]
        XCTAssertEqual(wed?.goldStreakLinkLeading, true)
        XCTAssertEqual(wed?.goldStreakLinkTrailing, false)
        XCTAssertEqual(wed?.leadingLinkKind, .gold)
        XCTAssertEqual(wed?.trailingLinkKind, .normal)

        let thu = byKey["2026-05-07"]
        XCTAssertEqual(thu?.goldStreakLinkLeading, false)
        XCTAssertEqual(thu?.goldStreakLinkTrailing, false)
        XCTAssertEqual(thu?.leadingLinkKind, .normal)
        XCTAssertEqual(thu?.trailingLinkKind, CalendarStreakLinkKind.none)

        XCTAssertEqual(summary.bestStreakInMonth, 4)
        XCTAssertEqual(summary.bestGoldStreakInMonth, 2)
    }

    func testGoldJokerGoldUsesNormalLinksAndDoesNotExtendGoldStreak() {
        let records: [String: StepDayRecord] = [
            "2026-05-04": makeRecord("2026-05-04", steps: 16_000),
            "2026-05-05": makeRecord("2026-05-05", steps: 4_000),
            "2026-05-06": makeRecord("2026-05-06", steps: 16_000)
        ]

        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 5, day: 7),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        let mon = byKey["2026-05-04"]
        XCTAssertEqual(mon?.streakLinkTrailing, true)
        XCTAssertEqual(mon?.goldStreakLinkTrailing, false)
        XCTAssertEqual(mon?.trailingLinkKind, .normal)

        let tue = byKey["2026-05-05"]
        XCTAssertEqual(tue?.status, .jokerSaved)
        XCTAssertEqual(tue?.isAutoJoker, true)
        XCTAssertEqual(tue?.goldStreakLinkLeading, false)
        XCTAssertEqual(tue?.goldStreakLinkTrailing, false)
        XCTAssertEqual(tue?.leadingLinkKind, .normal)
        XCTAssertEqual(tue?.trailingLinkKind, .normal)

        let wed = byKey["2026-05-06"]
        XCTAssertEqual(wed?.streakLinkLeading, true)
        XCTAssertEqual(wed?.goldStreakLinkLeading, false)
        XCTAssertEqual(wed?.leadingLinkKind, .normal)

        XCTAssertEqual(summary.bestGoldStreakInMonth, 1)
    }

    func testGoldRowWrapAndMidWeekMonthStartSuppressesLeadingGoldLink() {
        // May 31, 2026 is Sunday; Jun 1, 2026 is Monday.
        // Nov 30, 2026 is Monday; Dec 1, 2026 is Tuesday.
        let records: [String: StepDayRecord] = [
            "2026-05-31": makeRecord("2026-05-31", steps: 16_000),
            "2026-06-01": makeRecord("2026-06-01", steps: 16_200),
            "2026-11-30": makeRecord("2026-11-30", steps: 16_000),
            "2026-12-01": makeRecord("2026-12-01", steps: 16_500)
        ]

        let mayFromJune = CalendarMonthEngine.monthCalendar(
            monthOffset: -1,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 6, day: 3),
            calendar: Self.parisCalendar
        )
        let may31 = cellsByKey(from: mayFromJune)["2026-05-31"]
        XCTAssertEqual(may31?.weekdayIndex, 6)
        XCTAssertEqual(may31?.wrapsToNextRow, true)
        XCTAssertEqual(may31?.goldStreakLinkTrailing, true)
        XCTAssertEqual(may31?.trailingLinkKind, .gold)

        let juneSummary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 6, day: 3),
            calendar: Self.parisCalendar
        )
        let june1 = cellsByKey(from: juneSummary)["2026-06-01"]
        XCTAssertEqual(june1?.weekdayIndex, 0)
        XCTAssertEqual(june1?.wrapsFromPreviousRow, true)
        XCTAssertEqual(june1?.goldStreakLinkLeading, true)
        XCTAssertEqual(june1?.leadingLinkKind, .gold)

        let decSummary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 12, day: 5),
            calendar: Self.parisCalendar
        )
        let dec1 = cellsByKey(from: decSummary)["2026-12-01"]
        XCTAssertEqual(dec1?.weekdayIndex, 1)
        XCTAssertEqual(dec1?.dayNumber, 1)
        XCTAssertEqual(dec1?.goldStreakLinkLeading, true)
        XCTAssertEqual(dec1?.connectsLeadingInRow, false)
        XCTAssertEqual(dec1?.wrapsFromPreviousRow, false)
        XCTAssertEqual(dec1?.leadingLinkKind, CalendarStreakLinkKind.none)
    }

    func testBestGoldStreakInMonthTracksLongestRunAcrossBreaks() {
        let records: [String: StepDayRecord] = [
            // Run 1: 2 gold days
            "2026-06-01": makeRecord("2026-06-01", steps: 15_000),
            "2026-06-02": makeRecord("2026-06-02", steps: 15_500),
            // Break: normal goal day
            "2026-06-03": makeRecord("2026-06-03", steps: 12_000),
            // Run 2: 3 gold days
            "2026-06-04": makeRecord("2026-06-04", steps: 16_000),
            "2026-06-05": makeRecord("2026-06-05", steps: 15_200),
            "2026-06-06": makeRecord("2026-06-06", steps: 16_100),
            // Break: auto-joker
            "2026-06-07": makeRecord("2026-06-07", steps: 3_000),
            // Run 3: 1 gold day (today)
            "2026-06-08": makeRecord("2026-06-08", steps: 15_000),
            // Future gold record ignored
            "2026-06-09": makeRecord("2026-06-09", steps: 18_000)
        ]

        let summary = CalendarMonthEngine.monthCalendar(
            monthOffset: 0,
            records: records,
            goals: defaultGoals,
            referenceDate: makeDate(year: 2026, month: 6, day: 8),
            calendar: Self.parisCalendar
        )
        let byKey = cellsByKey(from: summary)

        XCTAssertEqual(summary.goldDaysCount, 6)
        XCTAssertEqual(summary.bestStreakInMonth, 7)
        XCTAssertEqual(summary.bestGoldStreakInMonth, 3)

        XCTAssertEqual(byKey["2026-06-09"]?.status, .future)
        XCTAssertEqual(byKey["2026-06-09"]?.goldStreakLinkLeading, false)
        XCTAssertEqual(byKey["2026-06-09"]?.goldStreakLinkTrailing, false)
        XCTAssertEqual(byKey["2026-06-09"]?.leadingLinkKind, CalendarStreakLinkKind.none)
        XCTAssertEqual(byKey["2026-06-09"]?.trailingLinkKind, CalendarStreakLinkKind.none)
    }
}

import Foundation

public enum DailyTier: String, Codable, Equatable, Sendable {
    case inProgress
    case goalReached
    case goldReached
}

public struct DailyProgress: Equatable, Sendable {
    public let steps: Int
    public let dailyGoal: Int
    public let goldGoal: Int
    public let mainRatio: Double
    public let goldRatio: Double
    public let percentage: Int
    public let tier: DailyTier
    public let remainingForMain: Int
    public let remainingForGold: Int

    public init(
        steps: Int,
        dailyGoal: Int,
        goldGoal: Int,
        mainRatio: Double,
        goldRatio: Double,
        percentage: Int,
        tier: DailyTier,
        remainingForMain: Int,
        remainingForGold: Int
    ) {
        self.steps = steps
        self.dailyGoal = dailyGoal
        self.goldGoal = goldGoal
        self.mainRatio = mainRatio
        self.goldRatio = goldRatio
        self.percentage = percentage
        self.tier = tier
        self.remainingForMain = remainingForMain
        self.remainingForGold = remainingForGold
    }
}

public struct DayBreakdown: Identifiable, Equatable, Sendable {
    public var id: String { dateKey }
    public let dateKey: String
    public let shortLabel: String
    public let steps: Int
    public let tier: DailyTier
    public let usedJoker: Bool
    public let isToday: Bool
    public let isFuture: Bool
    public let barRatioToGold: Double
    public let distanceMeters: Double
    public let floorsAscended: Int

    public init(
        dateKey: String,
        shortLabel: String,
        steps: Int,
        tier: DailyTier,
        usedJoker: Bool,
        isToday: Bool,
        isFuture: Bool,
        barRatioToGold: Double,
        distanceMeters: Double = 0,
        floorsAscended: Int = 0
    ) {
        self.dateKey = dateKey
        self.shortLabel = shortLabel
        self.steps = steps
        self.tier = tier
        self.usedJoker = usedJoker
        self.isToday = isToday
        self.isFuture = isFuture
        self.barRatioToGold = barRatioToGold
        self.distanceMeters = distanceMeters
        self.floorsAscended = floorsAscended
    }
}

public struct WeekSummary: Equatable, Sendable {
    public let weekOffset: Int
    public let weekIdentifier: String
    public let weekNumber: Int
    public let rangeLabel: String
    public let days: [DayBreakdown]
    public let totalSteps: Int
    public let dailyAverage: Int
    public let previousWeekAverage: Int
    public let deltaFromPreviousWeek: Int
    public let isWeeklyGoalMet: Bool
    public let goldDaysCount: Int
    public let jokerUsedInWeek: Bool
    public let totalDistanceMeters: Double

    public init(
        weekOffset: Int,
        weekIdentifier: String,
        weekNumber: Int,
        rangeLabel: String,
        days: [DayBreakdown],
        totalSteps: Int,
        dailyAverage: Int,
        previousWeekAverage: Int,
        deltaFromPreviousWeek: Int,
        isWeeklyGoalMet: Bool,
        goldDaysCount: Int,
        jokerUsedInWeek: Bool,
        totalDistanceMeters: Double = 0
    ) {
        self.weekOffset = weekOffset
        self.weekIdentifier = weekIdentifier
        self.weekNumber = weekNumber
        self.rangeLabel = rangeLabel
        self.days = days
        self.totalSteps = totalSteps
        self.dailyAverage = dailyAverage
        self.previousWeekAverage = previousWeekAverage
        self.deltaFromPreviousWeek = deltaFromPreviousWeek
        self.isWeeklyGoalMet = isWeeklyGoalMet
        self.goldDaysCount = goldDaysCount
        self.jokerUsedInWeek = jokerUsedInWeek
        self.totalDistanceMeters = totalDistanceMeters
    }
}

public enum StepMetricsEngine {
    private static let weekdayLabels = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]

    public static func dailyProgress(steps: Int, goals: UserGoals) -> DailyProgress {
        let dailyGoal = max(1, goals.dailyGoal)
        let goldGoal = max(dailyGoal + 1, goals.goldGoal)
        let mainRatio = min(max(Double(steps) / Double(dailyGoal), 0.0), 1.0)
        let goldRatio = steps > dailyGoal
            ? min(max(Double(steps - dailyGoal) / Double(goldGoal - dailyGoal), 0.0), 1.0)
            : 0.0
        let percentage = Int((Double(max(0, steps)) / Double(dailyGoal) * 100.0).rounded())

        let tier: DailyTier
        if steps >= goldGoal {
            tier = .goldReached
        } else if steps >= dailyGoal {
            tier = .goalReached
        } else {
            tier = .inProgress
        }

        return DailyProgress(
            steps: steps,
            dailyGoal: dailyGoal,
            goldGoal: goldGoal,
            mainRatio: mainRatio,
            goldRatio: goldRatio,
            percentage: percentage,
            tier: tier,
            remainingForMain: max(0, dailyGoal - steps),
            remainingForGold: max(0, goldGoal - steps)
        )
    }

    public static func weekSummary(
        weekOffset: Int,
        records: [String: StepDayRecord],
        goals: UserGoals,
        autoJokerKeys: Set<String> = [],
        referenceDate: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) -> WeekSummary {
        let dayKeys = DateKey.weekDayKeys(weekOffset: weekOffset, referenceDate: referenceDate, calendar: calendar)
        let todayKey = DateKey.string(from: referenceDate, calendar: calendar)
        let barDenominator = Double(max(1, goals.goldGoal))

        let days: [DayBreakdown] = dayKeys.enumerated().map { index, key in
            let record = records[key]
            let steps = record?.steps ?? 0
            let progress = dailyProgress(steps: steps, goals: goals)
            let label = index < weekdayLabels.count ? weekdayLabels[index] : ""
            let isFuture = key > todayKey
            let rawDistance = record?.distanceMeters ?? 0
            let distanceMeters = isFuture ? 0 : (rawDistance.isFinite ? max(0, rawDistance) : 0)
            let floorsAscended = isFuture ? 0 : max(0, record?.floorsAscended ?? 0)
            return DayBreakdown(
                dateKey: key,
                shortLabel: label,
                steps: steps,
                tier: progress.tier,
                usedJoker: (record?.usedJoker == true) || autoJokerKeys.contains(key),
                isToday: key == todayKey,
                isFuture: isFuture,
                barRatioToGold: min(max(Double(steps) / barDenominator, 0.0), 1.0),
                distanceMeters: distanceMeters,
                floorsAscended: floorsAscended
            )
        }

        let totalSteps = days.reduce(0) { $0 + $1.steps }
        let totalDistanceMeters = days.reduce(0.0) { $0 + ($1.isFuture ? 0.0 : $1.distanceMeters) }
        let excludedKeys = excludedJokerKeysForWeek(
            dayKeys: dayKeys,
            todayKey: todayKey,
            records: records,
            goals: goals,
            autoJokerKeys: autoJokerKeys
        )
        let countedDays = days.filter { !$0.isFuture && !excludedKeys.contains($0.dateKey) }
        let countedSteps = countedDays.reduce(0) { $0 + max(0, $1.steps) }
        let dailyAverage = countedDays.isEmpty ? 0 : (countedSteps / countedDays.count)
        let isWeeklyGoalMet = !countedDays.isEmpty && dailyAverage >= goals.weeklyAverageGoal
        let previousWeekAverage = rawWeekAverage(
            weekOffset: weekOffset - 1,
            records: records,
            goals: goals,
            autoJokerKeys: autoJokerKeys,
            todayKey: todayKey,
            referenceDate: referenceDate,
            calendar: calendar
        )
        let weekStartDate = dayKeys.first.flatMap { DateKey.date(from: $0, calendar: calendar) }
            ?? DateKey.startOfISOWeek(for: referenceDate, calendar: calendar)

        return WeekSummary(
            weekOffset: weekOffset,
            weekIdentifier: DateKey.isoWeekIdentifier(for: weekStartDate, calendar: calendar),
            weekNumber: DateKey.weekNumber(for: weekStartDate, calendar: calendar),
            rangeLabel: formattedRangeLabel(startKey: dayKeys.first, endKey: dayKeys.last, calendar: calendar),
            days: days,
            totalSteps: totalSteps,
            dailyAverage: dailyAverage,
            previousWeekAverage: previousWeekAverage,
            deltaFromPreviousWeek: dailyAverage - previousWeekAverage,
            isWeeklyGoalMet: isWeeklyGoalMet,
            goldDaysCount: days.filter { $0.tier == .goldReached }.count,
            jokerUsedInWeek: days.contains { $0.usedJoker },
            totalDistanceMeters: totalDistanceMeters
        )
    }

    public static func isWithinShortHistory(
        _ dateKey: String,
        referenceDate: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar,
        days: Int = 7
    ) -> Bool {
        guard DateKey.date(from: dateKey, calendar: calendar) != nil else {
            return false
        }
        let todayKey = DateKey.string(from: referenceDate, calendar: calendar)
        let cutoffKey = DateKey.addingDays(-(max(1, days) - 1), to: todayKey, calendar: calendar)
        return dateKey >= cutoffKey && dateKey <= todayKey
    }

    public static func buildSnapshot(
        records: [String: StepDayRecord],
        goals: UserGoals,
        referenceDate: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) -> WidgetSnapshot {
        let todayKey = DateKey.string(from: referenceDate, calendar: calendar)
        let todayRecord = records[todayKey]
        let streaks = StreakCalculator.compute(
            records: records,
            goals: goals,
            referenceDate: referenceDate,
            calendar: calendar
        )
        let summary = weekSummary(
            weekOffset: 0,
            records: records,
            goals: goals,
            autoJokerKeys: streaks.autoAppliedJokerDateKeys,
            referenceDate: referenceDate,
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
            todaySteps: todayRecord?.steps ?? 0,
            dailyGoal: goals.dailyGoal,
            goldGoal: goals.goldGoal,
            weeklyAverageGoal: goals.weeklyAverageGoal,
            weeklyAverage: summary.dailyAverage,
            dailyStreak: streaks.currentDailyStreak,
            weeklyStreak: streaks.currentWeeklyStreak,
            jokersRemaining: streaks.jokersRemainingThisWeek,
            usedJokerToday: todayRecord?.usedJoker ?? false,
            goldStreak: streaks.currentGoldStreak,
            weekNumber: summary.weekNumber,
            weekRangeLabel: summary.rangeLabel,
            weekDays: widgetDays,
            weeklyTotalSteps: summary.totalSteps,
            weeklyDistanceMeters: summary.totalDistanceMeters,
            weeklyGoldDaysCount: summary.goldDaysCount,
            weeklyPreviousAverage: summary.previousWeekAverage,
            weeklyDeltaFromPrevious: summary.deltaFromPreviousWeek,
            lastUpdated: referenceDate
        )
    }

    private static func excludedJokerKeysForWeek(
        dayKeys: [String],
        todayKey: String,
        records: [String: StepDayRecord],
        goals: UserGoals,
        autoJokerKeys: Set<String>
    ) -> Set<String> {
        let limit = max(0, goals.weeklyJokerLimit)
        guard limit > 0 else {
            return []
        }

        let eligibleKeys = dayKeys.filter { key in
            guard key <= todayKey else { return false }
            let steps = max(0, records[key]?.steps ?? 0)
            return dailyProgress(steps: steps, goals: goals).tier == .inProgress
        }

        var excluded: Set<String> = []
        for key in eligibleKeys where records[key]?.usedJoker == true {
            guard excluded.count < limit else { break }
            excluded.insert(key)
        }
        if excluded.count < limit {
            for key in eligibleKeys where autoJokerKeys.contains(key) && !excluded.contains(key) {
                guard excluded.count < limit else { break }
                excluded.insert(key)
            }
        }
        return excluded
    }

    private static func rawWeekAverage(
        weekOffset: Int,
        records: [String: StepDayRecord],
        goals: UserGoals,
        autoJokerKeys: Set<String>,
        todayKey: String,
        referenceDate: Date,
        calendar: Calendar
    ) -> Int {
        let dayKeys = DateKey.weekDayKeys(weekOffset: weekOffset, referenceDate: referenceDate, calendar: calendar)
        let excludedKeys = excludedJokerKeysForWeek(
            dayKeys: dayKeys,
            todayKey: todayKey,
            records: records,
            goals: goals,
            autoJokerKeys: autoJokerKeys
        )
        var countedSteps = 0
        var countedDays = 0
        for key in dayKeys where key <= todayKey && !excludedKeys.contains(key) {
            countedSteps += max(0, records[key]?.steps ?? 0)
            countedDays += 1
        }
        return countedDays > 0 ? (countedSteps / countedDays) : 0
    }

    private static func formattedRangeLabel(startKey: String?, endKey: String?, calendar: Calendar) -> String {
        guard
            let startKey,
            let endKey,
            let startDate = DateKey.date(from: startKey, calendar: calendar),
            let endDate = DateKey.date(from: endKey, calendar: calendar)
        else {
            return ""
        }

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "d MMM"
        return "\(formatter.string(from: startDate)) – \(formatter.string(from: endDate))"
    }
}

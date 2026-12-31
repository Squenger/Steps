import Foundation

public struct StreakReport: Equatable, Sendable {
    public let currentDailyStreak: Int
    public let bestDailyStreak: Int
    public let currentWeeklyStreak: Int
    public let bestWeeklyStreak: Int
    public let jokersRemainingThisWeek: Int
    public let autoAppliedJokerDateKeys: Set<String>
    public let currentGoldStreak: Int
    public let bestGoldStreak: Int

    public init(
        currentDailyStreak: Int,
        bestDailyStreak: Int,
        currentWeeklyStreak: Int,
        bestWeeklyStreak: Int,
        jokersRemainingThisWeek: Int,
        autoAppliedJokerDateKeys: Set<String>,
        currentGoldStreak: Int = 0,
        bestGoldStreak: Int = 0
    ) {
        self.currentDailyStreak = currentDailyStreak
        self.bestDailyStreak = bestDailyStreak
        self.currentWeeklyStreak = currentWeeklyStreak
        self.bestWeeklyStreak = bestWeeklyStreak
        self.jokersRemainingThisWeek = jokersRemainingThisWeek
        self.autoAppliedJokerDateKeys = autoAppliedJokerDateKeys
        self.currentGoldStreak = currentGoldStreak
        self.bestGoldStreak = bestGoldStreak
    }
}

public enum StreakCalculator {
    public static func compute(
        records: [String: StepDayRecord],
        goals: UserGoals,
        referenceDate: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) -> StreakReport {
        let dailyGoal = max(1, goals.dailyGoal)
        let goldGoal = max(dailyGoal + 1, goals.goldGoal)
        let weeklyAverageGoal = max(1, goals.weeklyAverageGoal)
        let weeklyJokerLimit = max(0, goals.weeklyJokerLimit)
        let todayKey = DateKey.string(from: referenceDate, calendar: calendar)
        let currentWeekID = DateKey.isoWeekIdentifier(for: referenceDate, calendar: calendar)

        let validKeys = records.keys
            .filter { $0 <= todayKey && DateKey.date(from: $0, calendar: calendar) != nil }
            .sorted()

        guard let earliestKey = validKeys.first,
              let earliestDate = DateKey.date(from: earliestKey, calendar: calendar) else {
            return StreakReport(
                currentDailyStreak: 0,
                bestDailyStreak: 0,
                currentWeeklyStreak: 0,
                bestWeeklyStreak: 0,
                jokersRemainingThisWeek: weeklyJokerLimit,
                autoAppliedJokerDateKeys: [],
                currentGoldStreak: 0,
                bestGoldStreak: 0
            )
        }

        // Reserve explicit manual jokers per ISO week before auto-applying so user intent wins.
        var reservedManualByWeek: [String: Int] = [:]
        for key in validKeys where records[key]?.usedJoker == true {
            let weekID = weekIdentifier(for: key, calendar: calendar)
            reservedManualByWeek[weekID, default: 0] += 1
        }

        var manualConsumedByWeek: [String: Int] = [:]
        var autoUsedByWeek: [String: Int] = [:]
        var autoAppliedJokerDateKeys: Set<String> = []
        var effectiveJokerDateKeys: Set<String> = []
        var runningDaily = 0
        var bestDaily = 0
        var runningGold = 0
        var bestGold = 0

        var key = earliestKey
        while key <= todayKey {
            let record = records[key]
            let steps = record?.steps ?? 0
            let weekID = weekIdentifier(for: key, calendar: calendar)
            let isManualJoker = record?.usedJoker == true

            if steps >= dailyGoal {
                runningDaily += 1
                bestDaily = max(bestDaily, runningDaily)
            } else if key == todayKey {
                // Today is still in progress: keep running streak intact without incrementing or resetting.
                if isManualJoker && manualConsumedByWeek[weekID, default: 0] < weeklyJokerLimit {
                    manualConsumedByWeek[weekID, default: 0] += 1
                    effectiveJokerDateKeys.insert(key)
                }
            } else {
                let manualConsumed = manualConsumedByWeek[weekID, default: 0]
                let autoUsed = autoUsedByWeek[weekID, default: 0]
                if isManualJoker && manualConsumed < weeklyJokerLimit {
                    manualConsumedByWeek[weekID, default: 0] = manualConsumed + 1
                    effectiveJokerDateKeys.insert(key)
                } else if runningDaily > 0 && (reservedManualByWeek[weekID, default: 0] + autoUsed) < weeklyJokerLimit {
                    autoUsedByWeek[weekID, default: 0] = autoUsed + 1
                    autoAppliedJokerDateKeys.insert(key)
                    effectiveJokerDateKeys.insert(key)
                } else {
                    runningDaily = 0
                }
            }

            if steps >= goldGoal {
                runningGold += 1
                bestGold = max(bestGold, runningGold)
            } else if key == todayKey {
                // Today is still in progress: keep active gold streak intact without incrementing or resetting.
            } else {
                // Strictly consecutive gold days only: neither normal-goal days nor jokers extend a gold streak.
                runningGold = 0
            }

            let nextKey = DateKey.addingDays(1, to: key, calendar: calendar)
            guard nextKey > key else { break }
            key = nextKey
        }

        let currentWeekUsed = min(
            weeklyJokerLimit,
            reservedManualByWeek[currentWeekID, default: 0] + autoUsedByWeek[currentWeekID, default: 0]
        )
        let jokersRemainingThisWeek = max(0, weeklyJokerLimit - currentWeekUsed)

        let (currentWeekly, bestWeekly) = computeWeeklyStreak(
            earliestDate: earliestDate,
            referenceDate: referenceDate,
            todayKey: todayKey,
            records: records,
            effectiveJokerDateKeys: effectiveJokerDateKeys,
            weeklyAverageGoal: weeklyAverageGoal,
            calendar: calendar
        )

        return StreakReport(
            currentDailyStreak: runningDaily,
            bestDailyStreak: bestDaily,
            currentWeeklyStreak: currentWeekly,
            bestWeeklyStreak: bestWeekly,
            jokersRemainingThisWeek: jokersRemainingThisWeek,
            autoAppliedJokerDateKeys: autoAppliedJokerDateKeys,
            currentGoldStreak: runningGold,
            bestGoldStreak: bestGold
        )
    }

    private static func computeWeeklyStreak(
        earliestDate: Date,
        referenceDate: Date,
        todayKey: String,
        records: [String: StepDayRecord],
        effectiveJokerDateKeys: Set<String>,
        weeklyAverageGoal: Int,
        calendar: Calendar
    ) -> (current: Int, best: Int) {
        let earliestWeekStartKey = DateKey.string(
            from: DateKey.startOfISOWeek(for: earliestDate, calendar: calendar),
            calendar: calendar
        )
        let currentWeekStartKey = DateKey.string(
            from: DateKey.startOfISOWeek(for: referenceDate, calendar: calendar),
            calendar: calendar
        )

        var runningWeekly = 0
        var bestWeekly = 0
        var currentWeekly = 0
        var weekStartKey = earliestWeekStartKey

        while weekStartKey <= currentWeekStartKey {
            var countedSteps = 0
            var countedDays = 0
            for dayOffset in 0..<7 {
                let dayKey = DateKey.addingDays(dayOffset, to: weekStartKey, calendar: calendar)
                if dayKey <= todayKey && !effectiveJokerDateKeys.contains(dayKey) {
                    countedSteps += max(0, records[dayKey]?.steps ?? 0)
                    countedDays += 1
                }
            }

            if weekStartKey < currentWeekStartKey {
                // Joker days are excluded from both total and divisor of the weekly average.
                if countedDays > 0 && (countedSteps / countedDays) >= weeklyAverageGoal {
                    runningWeekly += 1
                    bestWeekly = max(bestWeekly, runningWeekly)
                } else {
                    runningWeekly = 0
                }
            } else {
                if countedDays > 0 && countedSteps > 0 && (countedSteps / countedDays) >= weeklyAverageGoal {
                    currentWeekly = runningWeekly + 1
                    bestWeekly = max(bestWeekly, currentWeekly)
                } else {
                    currentWeekly = runningWeekly
                }
            }

            let nextWeekStartKey = DateKey.addingDays(7, to: weekStartKey, calendar: calendar)
            guard nextWeekStartKey > weekStartKey else { break }
            weekStartKey = nextWeekStartKey
        }

        return (currentWeekly, bestWeekly)
    }

    private static func weekIdentifier(for dateKey: String, calendar: Calendar) -> String {
        guard let date = DateKey.date(from: dateKey, calendar: calendar) else { return dateKey }
        return DateKey.isoWeekIdentifier(for: date, calendar: calendar)
    }
}

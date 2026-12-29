import Foundation

public enum CalendarDayStatus: String, Codable, Equatable, Sendable {
    case future
    case empty
    case missed
    case jokerSaved
    case goalReached
    case goldReached

    public var isStreakParticipating: Bool {
        switch self {
        case .goalReached, .goldReached, .jokerSaved:
            return true
        case .future, .empty, .missed:
            return false
        }
    }
}

public enum CalendarStreakLinkKind: String, Codable, Equatable, Sendable {
    case none
    case normal
    case gold
}

public struct CalendarDayCell: Identifiable, Equatable, Sendable {
    public let id: String
    public let dateKey: String?
    public let dayNumber: Int?
    public let weekdayIndex: Int
    public let steps: Int
    public let distanceMeters: Double
    public let floorsAscended: Int
    public let status: CalendarDayStatus
    public let isToday: Bool
    public let isInMonth: Bool
    public let isJokerSaved: Bool
    public let isAutoJoker: Bool
    public let streakLinkLeading: Bool
    public let streakLinkTrailing: Bool
    public let connectsLeadingInRow: Bool
    public let connectsTrailingInRow: Bool
    public let wrapsFromPreviousRow: Bool
    public let wrapsToNextRow: Bool
    public let goldStreakLinkLeading: Bool
    public let goldStreakLinkTrailing: Bool
    public let leadingLinkKind: CalendarStreakLinkKind
    public let trailingLinkKind: CalendarStreakLinkKind

    public init(
        id: String,
        dateKey: String?,
        dayNumber: Int?,
        weekdayIndex: Int,
        steps: Int,
        distanceMeters: Double,
        floorsAscended: Int,
        status: CalendarDayStatus,
        isToday: Bool,
        isInMonth: Bool,
        isJokerSaved: Bool,
        isAutoJoker: Bool,
        streakLinkLeading: Bool,
        streakLinkTrailing: Bool,
        connectsLeadingInRow: Bool,
        connectsTrailingInRow: Bool,
        wrapsFromPreviousRow: Bool,
        wrapsToNextRow: Bool,
        goldStreakLinkLeading: Bool = false,
        goldStreakLinkTrailing: Bool = false,
        leadingLinkKind: CalendarStreakLinkKind = .none,
        trailingLinkKind: CalendarStreakLinkKind = .none
    ) {
        self.id = id
        self.dateKey = dateKey
        self.dayNumber = dayNumber
        self.weekdayIndex = weekdayIndex
        self.steps = steps
        self.distanceMeters = distanceMeters
        self.floorsAscended = floorsAscended
        self.status = status
        self.isToday = isToday
        self.isInMonth = isInMonth
        self.isJokerSaved = isJokerSaved
        self.isAutoJoker = isAutoJoker
        self.streakLinkLeading = streakLinkLeading
        self.streakLinkTrailing = streakLinkTrailing
        self.connectsLeadingInRow = connectsLeadingInRow
        self.connectsTrailingInRow = connectsTrailingInRow
        self.wrapsFromPreviousRow = wrapsFromPreviousRow
        self.wrapsToNextRow = wrapsToNextRow
        self.goldStreakLinkLeading = goldStreakLinkLeading
        self.goldStreakLinkTrailing = goldStreakLinkTrailing
        self.leadingLinkKind = leadingLinkKind
        self.trailingLinkKind = trailingLinkKind
    }
}

public struct CalendarMonthSummary: Equatable, Sendable {
    public let monthOffset: Int
    public let year: Int
    public let month: Int
    public let monthTitle: String
    public let weeks: [[CalendarDayCell]]
    public let goalDaysCount: Int
    public let standardGoalDaysCount: Int
    public let goldDaysCount: Int
    public let jokerDaysCount: Int
    public let bestStreakInMonth: Int
    public let totalSteps: Int
    public let totalDistanceMeters: Double
    public let elapsedDaysCount: Int
    public let dailyAverage: Int
    public let bestGoldStreakInMonth: Int

    public init(
        monthOffset: Int,
        year: Int,
        month: Int,
        monthTitle: String,
        weeks: [[CalendarDayCell]],
        goalDaysCount: Int,
        standardGoalDaysCount: Int,
        goldDaysCount: Int,
        jokerDaysCount: Int,
        bestStreakInMonth: Int,
        totalSteps: Int,
        totalDistanceMeters: Double,
        elapsedDaysCount: Int,
        dailyAverage: Int,
        bestGoldStreakInMonth: Int = 0
    ) {
        self.monthOffset = monthOffset
        self.year = year
        self.month = month
        self.monthTitle = monthTitle
        self.weeks = weeks
        self.goalDaysCount = goalDaysCount
        self.standardGoalDaysCount = standardGoalDaysCount
        self.goldDaysCount = goldDaysCount
        self.jokerDaysCount = jokerDaysCount
        self.bestStreakInMonth = bestStreakInMonth
        self.totalSteps = totalSteps
        self.totalDistanceMeters = totalDistanceMeters
        self.elapsedDaysCount = elapsedDaysCount
        self.dailyAverage = dailyAverage
        self.bestGoldStreakInMonth = bestGoldStreakInMonth
    }
}

public enum CalendarMonthEngine {
    private static let monthNames: [String] = [
        "Janvier", "Février", "Mars", "Avril", "Mai", "Juin",
        "Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre"
    ]

    public static func monthCalendar(
        monthOffset: Int,
        records: [String: StepDayRecord],
        goals: UserGoals,
        referenceDate: Date = Date(),
        calendar: Calendar = DateKey.isoCalendar
    ) -> CalendarMonthSummary {
        var iso = calendar
        iso.firstWeekday = 2
        iso.minimumDaysInFirstWeek = 4

        let dailyGoal = max(1, goals.dailyGoal)
        let goldGoal = max(dailyGoal + 1, goals.goldGoal)
        let weeklyJokerLimit = max(0, goals.weeklyJokerLimit)
        let todayKey = DateKey.string(from: referenceDate, calendar: iso)

        // Anchor shifting to day 1 so offsets from day 29/30/31 never overflow into the following month.
        let refComponents = iso.dateComponents([.year, .month], from: referenceDate)
        var firstOfRefComponents = DateComponents()
        firstOfRefComponents.year = refComponents.year ?? 1970
        firstOfRefComponents.month = refComponents.month ?? 1
        firstOfRefComponents.day = 1
        let firstOfRefMonth = iso.date(from: firstOfRefComponents)
            .map { iso.startOfDay(for: $0) } ?? iso.startOfDay(for: referenceDate)

        let firstOfTargetMonth = iso.date(byAdding: .month, value: monthOffset, to: firstOfRefMonth)
            .map { iso.startOfDay(for: $0) } ?? firstOfRefMonth

        let targetComponents = iso.dateComponents([.year, .month], from: firstOfTargetMonth)
        let year = targetComponents.year ?? 1970
        let month = targetComponents.month ?? 1
        let monthName = (1...monthNames.count).contains(month) ? monthNames[month - 1] : ""
        let monthTitle = "\(monthName) \(year)"
        let daysInMonth = iso.range(of: .day, in: .month, for: firstOfTargetMonth)?.count ?? 30

        let streakState = evaluateStreaksAndJokers(
            records: records,
            dailyGoal: dailyGoal,
            goldGoal: goldGoal,
            weeklyJokerLimit: weeklyJokerLimit,
            todayKey: todayKey,
            calendar: iso
        )

        let weekdayOfFirstDay = iso.component(.weekday, from: firstOfTargetMonth)
        let leadingBlankCount = (weekdayOfFirstDay + 5) % 7

        var flatCells: [CalendarDayCell] = []
        flatCells.reserveCapacity(42)

        for index in 0..<leadingBlankCount {
            flatCells.append(makePaddingCell(id: "pad-leading-\(index)", weekdayIndex: index))
        }

        var standardGoalDaysCount = 0
        var goldDaysCount = 0
        var jokerDaysCount = 0
        var runningInMonth = 0
        var bestStreakInMonth = 0
        var runningGoldInMonth = 0
        var bestGoldStreakInMonth = 0
        var totalSteps = 0
        var totalDistanceMeters = 0.0
        var elapsedDaysCount = 0

        for dayNumber in 1...daysInMonth {
            let key = String(format: "%04d-%02d-%02d", year, month, dayNumber)
            let weekdayIndex = (leadingBlankCount + dayNumber - 1) % 7
            let isFuture = key > todayKey
            let isToday = key == todayKey

            if isFuture {
                flatCells.append(
                    CalendarDayCell(
                        id: key,
                        dateKey: key,
                        dayNumber: dayNumber,
                        weekdayIndex: weekdayIndex,
                        steps: 0,
                        distanceMeters: 0,
                        floorsAscended: 0,
                        status: .future,
                        isToday: false,
                        isInMonth: true,
                        isJokerSaved: false,
                        isAutoJoker: false,
                        streakLinkLeading: false,
                        streakLinkTrailing: false,
                        connectsLeadingInRow: false,
                        connectsTrailingInRow: false,
                        wrapsFromPreviousRow: false,
                        wrapsToNextRow: false,
                        goldStreakLinkLeading: false,
                        goldStreakLinkTrailing: false,
                        leadingLinkKind: .none,
                        trailingLinkKind: .none
                    )
                )
                runningInMonth = 0
                runningGoldInMonth = 0
                continue
            }

            let record = records[key]
            let steps = max(0, record?.steps ?? 0)
            let rawDistance = record?.distanceMeters ?? 0
            let distanceMeters = rawDistance.isFinite ? max(0, rawDistance) : 0
            let floorsAscended = max(0, record?.floorsAscended ?? 0)

            let progress = StepMetricsEngine.dailyProgress(steps: steps, goals: goals)
            let status: CalendarDayStatus
            switch progress.tier {
            case .goldReached:
                status = .goldReached
            case .goalReached:
                status = .goalReached
            case .inProgress:
                if streakState.jokerSavedKeys.contains(key) {
                    status = .jokerSaved
                } else {
                    status = steps > 0 ? .missed : .empty
                }
            }

            let isJokerSaved = status == .jokerSaved
            let isAutoJoker = isJokerSaved && streakState.autoAppliedJokerKeys.contains(key)

            let prevKey = DateKey.addingDays(-1, to: key, calendar: iso)
            let nextKey = DateKey.addingDays(1, to: key, calendar: iso)
            let isStreakLinked = streakState.streakLinkedKeys.contains(key)
            let streakLinkLeading = isStreakLinked && streakState.streakLinkedKeys.contains(prevKey)
            let streakLinkTrailing = isStreakLinked && streakState.streakLinkedKeys.contains(nextKey)
            let connectsLeadingInRow = streakLinkLeading && weekdayIndex > 0 && dayNumber > 1
            let connectsTrailingInRow = streakLinkTrailing && weekdayIndex < 6 && dayNumber < daysInMonth
            let wrapsFromPreviousRow = streakLinkLeading && weekdayIndex == 0
            let wrapsToNextRow = streakLinkTrailing && weekdayIndex == 6

            let isGoldDay = streakState.goldLinkedKeys.contains(key)
            let goldStreakLinkLeading = isGoldDay && streakState.goldLinkedKeys.contains(prevKey)
            let goldStreakLinkTrailing = isGoldDay && streakState.goldLinkedKeys.contains(nextKey)
            let hasVisualLeading = connectsLeadingInRow || wrapsFromPreviousRow
            let hasVisualTrailing = connectsTrailingInRow || wrapsToNextRow
            let leadingLinkKind: CalendarStreakLinkKind = !hasVisualLeading
                ? .none
                : (goldStreakLinkLeading ? .gold : .normal)
            let trailingLinkKind: CalendarStreakLinkKind = !hasVisualTrailing
                ? .none
                : (goldStreakLinkTrailing ? .gold : .normal)

            switch status {
            case .goalReached:
                standardGoalDaysCount += 1
                runningInMonth += 1
                bestStreakInMonth = max(bestStreakInMonth, runningInMonth)
                runningGoldInMonth = 0
            case .goldReached:
                goldDaysCount += 1
                runningInMonth += 1
                bestStreakInMonth = max(bestStreakInMonth, runningInMonth)
                runningGoldInMonth += 1
                bestGoldStreakInMonth = max(bestGoldStreakInMonth, runningGoldInMonth)
            case .jokerSaved:
                jokerDaysCount += 1
                runningGoldInMonth = 0
            case .missed, .empty, .future:
                runningInMonth = 0
                runningGoldInMonth = 0
            }

            totalSteps += steps
            totalDistanceMeters += distanceMeters
            elapsedDaysCount += 1

            flatCells.append(
                CalendarDayCell(
                    id: key,
                    dateKey: key,
                    dayNumber: dayNumber,
                    weekdayIndex: weekdayIndex,
                    steps: steps,
                    distanceMeters: distanceMeters,
                    floorsAscended: floorsAscended,
                    status: status,
                    isToday: isToday,
                    isInMonth: true,
                    isJokerSaved: isJokerSaved,
                    isAutoJoker: isAutoJoker,
                    streakLinkLeading: streakLinkLeading,
                    streakLinkTrailing: streakLinkTrailing,
                    connectsLeadingInRow: connectsLeadingInRow,
                    connectsTrailingInRow: connectsTrailingInRow,
                    wrapsFromPreviousRow: wrapsFromPreviousRow,
                    wrapsToNextRow: wrapsToNextRow,
                    goldStreakLinkLeading: goldStreakLinkLeading,
                    goldStreakLinkTrailing: goldStreakLinkTrailing,
                    leadingLinkKind: leadingLinkKind,
                    trailingLinkKind: trailingLinkKind
                )
            )
        }

        var trailingIndex = 0
        while flatCells.count % 7 != 0 {
            flatCells.append(
                makePaddingCell(id: "pad-trailing-\(trailingIndex)", weekdayIndex: flatCells.count % 7)
            )
            trailingIndex += 1
        }

        let weeks = stride(from: 0, to: flatCells.count, by: 7).map { start in
            Array(flatCells[start..<min(start + 7, flatCells.count)])
        }
        let goalDaysCount = standardGoalDaysCount + goldDaysCount
        let dailyAverage = elapsedDaysCount > 0 ? totalSteps / elapsedDaysCount : 0

        return CalendarMonthSummary(
            monthOffset: monthOffset,
            year: year,
            month: month,
            monthTitle: monthTitle,
            weeks: weeks,
            goalDaysCount: goalDaysCount,
            standardGoalDaysCount: standardGoalDaysCount,
            goldDaysCount: goldDaysCount,
            jokerDaysCount: jokerDaysCount,
            bestStreakInMonth: bestStreakInMonth,
            totalSteps: totalSteps,
            totalDistanceMeters: totalDistanceMeters,
            elapsedDaysCount: elapsedDaysCount,
            dailyAverage: dailyAverage,
            bestGoldStreakInMonth: bestGoldStreakInMonth
        )
    }

    private struct StreakEvaluationState {
        var jokerSavedKeys: Set<String> = []
        var autoAppliedJokerKeys: Set<String> = []
        var streakLinkedKeys: Set<String> = []
        var goldLinkedKeys: Set<String> = []
    }

    // Mirrors StreakCalculator.compute rules exactly so auto-joker assignment stays identical across views.
    private static func evaluateStreaksAndJokers(
        records: [String: StepDayRecord],
        dailyGoal: Int,
        goldGoal: Int,
        weeklyJokerLimit: Int,
        todayKey: String,
        calendar: Calendar
    ) -> StreakEvaluationState {
        let validKeys = records.keys
            .filter { $0 <= todayKey && DateKey.date(from: $0, calendar: calendar) != nil }
            .sorted()

        guard let earliestKey = validKeys.first else {
            return StreakEvaluationState()
        }

        var reservedManualByWeek: [String: Int] = [:]
        for key in validKeys where records[key]?.usedJoker == true {
            let weekID = weekIdentifier(for: key, calendar: calendar)
            reservedManualByWeek[weekID, default: 0] += 1
        }

        var manualConsumedByWeek: [String: Int] = [:]
        var autoUsedByWeek: [String: Int] = [:]
        var runningDaily = 0
        var state = StreakEvaluationState()

        var key = earliestKey
        while key <= todayKey {
            let record = records[key]
            let steps = record?.steps ?? 0
            let weekID = weekIdentifier(for: key, calendar: calendar)
            let isManualJoker = record?.usedJoker == true

            if steps >= goldGoal {
                state.goldLinkedKeys.insert(key)
            }

            if steps >= dailyGoal {
                runningDaily += 1
                state.streakLinkedKeys.insert(key)
            } else if key == todayKey {
                if isManualJoker && manualConsumedByWeek[weekID, default: 0] < weeklyJokerLimit {
                    manualConsumedByWeek[weekID, default: 0] += 1
                    state.jokerSavedKeys.insert(key)
                    if runningDaily > 0 {
                        state.streakLinkedKeys.insert(key)
                    }
                }
            } else {
                let manualConsumed = manualConsumedByWeek[weekID, default: 0]
                let autoUsed = autoUsedByWeek[weekID, default: 0]
                if isManualJoker && manualConsumed < weeklyJokerLimit {
                    manualConsumedByWeek[weekID, default: 0] = manualConsumed + 1
                    state.jokerSavedKeys.insert(key)
                    if runningDaily > 0 {
                        state.streakLinkedKeys.insert(key)
                    }
                } else if runningDaily > 0 && (reservedManualByWeek[weekID, default: 0] + autoUsed) < weeklyJokerLimit {
                    autoUsedByWeek[weekID, default: 0] = autoUsed + 1
                    state.autoAppliedJokerKeys.insert(key)
                    state.jokerSavedKeys.insert(key)
                    state.streakLinkedKeys.insert(key)
                } else {
                    runningDaily = 0
                }
            }

            let nextKey = DateKey.addingDays(1, to: key, calendar: calendar)
            guard nextKey > key else { break }
            key = nextKey
        }

        return state
    }

    private static func makePaddingCell(id: String, weekdayIndex: Int) -> CalendarDayCell {
        CalendarDayCell(
            id: id,
            dateKey: nil,
            dayNumber: nil,
            weekdayIndex: weekdayIndex,
            steps: 0,
            distanceMeters: 0,
            floorsAscended: 0,
            status: .empty,
            isToday: false,
            isInMonth: false,
            isJokerSaved: false,
            isAutoJoker: false,
            streakLinkLeading: false,
            streakLinkTrailing: false,
            connectsLeadingInRow: false,
            connectsTrailingInRow: false,
            wrapsFromPreviousRow: false,
            wrapsToNextRow: false,
            goldStreakLinkLeading: false,
            goldStreakLinkTrailing: false,
            leadingLinkKind: .none,
            trailingLinkKind: .none
        )
    }

    private static func weekIdentifier(for dateKey: String, calendar: Calendar) -> String {
        guard let date = DateKey.date(from: dateKey, calendar: calendar) else { return dateKey }
        return DateKey.isoWeekIdentifier(for: date, calendar: calendar)
    }
}

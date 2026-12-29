import AppIntents
import SwiftUI
import WidgetKit

public struct LargeWeeklyWidgetView: View {
    public let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    private struct ResolvedWeek {
        let weekNumber: Int
        let rangeLabel: String
        let days: [WidgetWeekDay]
        let totalSteps: Int
        let totalDistanceMeters: Double
        let goldDaysCount: Int
    }

    private var goals: UserGoals {
        let safeDaily = max(1, snapshot.dailyGoal)
        let safeGold = max(safeDaily + 1, snapshot.goldGoal)
        let safeWeekly = max(1, snapshot.weeklyAverageGoal)
        return UserGoals(
            dailyGoal: safeDaily,
            goldGoal: safeGold,
            weeklyAverageGoal: safeWeekly
        )
    }

    private var resolvedWeek: ResolvedWeek {
        let referenceDate = DateKey.date(from: snapshot.dateKey) ?? snapshot.lastUpdated

        if !snapshot.weekDays.isEmpty {
            let safeDistance = snapshot.weeklyDistanceMeters.isFinite
                ? max(0, snapshot.weeklyDistanceMeters)
                : 0
            let safeWeekNumber = snapshot.weekNumber > 0
                ? snapshot.weekNumber
                : DateKey.weekNumber(for: referenceDate)

            return ResolvedWeek(
                weekNumber: safeWeekNumber,
                rangeLabel: snapshot.weekRangeLabel,
                days: snapshot.weekDays,
                totalSteps: max(0, snapshot.weeklyTotalSteps),
                totalDistanceMeters: safeDistance,
                goldDaysCount: max(0, snapshot.weeklyGoldDaysCount)
            )
        }

        // Graceful fallback for unrefreshed v1.0–v1.3 snapshots without weekly day rows.
        let fallbackSummary = StepMetricsEngine.weekSummary(
            weekOffset: 0,
            records: [
                snapshot.dateKey: StepDayRecord(
                    dateKey: snapshot.dateKey,
                    steps: max(0, snapshot.todaySteps),
                    usedJoker: snapshot.usedJokerToday
                )
            ],
            goals: goals,
            referenceDate: referenceDate
        )

        let mappedDays = fallbackSummary.days.map { day in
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

        return ResolvedWeek(
            weekNumber: fallbackSummary.weekNumber,
            rangeLabel: fallbackSummary.rangeLabel,
            days: mappedDays,
            totalSteps: max(0, fallbackSummary.totalSteps),
            totalDistanceMeters: fallbackSummary.totalDistanceMeters.isFinite
                ? max(0, fallbackSummary.totalDistanceMeters)
                : 0,
            goldDaysCount: max(0, fallbackSummary.goldDaysCount)
        )
    }

    public var body: some View {
        let currentGoals = goals
        let week = resolvedWeek
        let isTodayGold = StepMetricsEngine.dailyProgress(
            steps: max(0, snapshot.todaySteps),
            goals: currentGoals
        ).tier == .goldReached

        VStack(alignment: .leading, spacing: 0) {
            headerRow(week: week)

            Spacer(minLength: 0)
            hairlineHorizontal
            Spacer(minLength: 0)

            metricsStrip(week: week, goals: currentGoals)

            Spacer(minLength: 0)
            hairlineHorizontal
            Spacer(minLength: 0)

            weeklyBreakdownSection(week: week, goals: currentGoals)

            Spacer(minLength: 0)
            hairlineHorizontal
            Spacer(minLength: 0)

            footerRow(week: week)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay {
            ContainerRelativeShape()
                .strokeBorder(
                    isTodayGold
                        ? ChronoColorScale.goldAccent.opacity(0.38)
                        : (snapshot.activeStreak.isGold ? ChronoColorScale.goldAccent.opacity(0.28) : ChronoColorScale.hairline),
                    lineWidth: 1
                )
        }
    }

    // MARK: - Header

    private func headerRow(week: ResolvedWeek) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Semaine \(week.weekNumber)")
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if !week.rangeLabel.isEmpty {
                    Text(week.rangeLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(ChronoColorScale.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 8)

            Button(intent: RefreshStepsIntent()) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Actualiser les pas")
        }
    }

    // MARK: - Metrics Strip

    private func metricsStrip(week: ResolvedWeek, goals: UserGoals) -> some View {
        HStack(alignment: .top, spacing: 0) {
            averageColumn(goals: goals)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
                .padding(.trailing, 10)

            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(width: 1)

            streakColumn(goldCount: week.goldDaysCount)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
                .padding(.leading, 10)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metricsAccessibilitySummary(week: week, goals: goals))
    }

    private func averageColumn(goals: UserGoals) -> some View {
        let weeklyAverage = max(0, snapshot.weeklyAverage)
        let weeklyGoal = max(1, goals.weeklyAverageGoal)
        let isGoalMet = weeklyAverage >= weeklyGoal
        let remaining = max(0, weeklyGoal - weeklyAverage)

        return VStack(alignment: .leading, spacing: 1) {
            Text("Moyenne sem.")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)

            Text(ChronoColorScale.formatSteps(weeklyAverage))
                .font(.system(size: 18, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            if isGoalMet {
                HStack(spacing: 3) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Obj. \(compactGoal(weeklyGoal)) validé")
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .font(.system(size: 10.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.goalGreen)
            } else {
                Text("Reste \(ChronoColorScale.formatSteps(remaining))/j")
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }

    private func streakColumn(goldCount: Int) -> some View {
        let activeStreak = snapshot.activeStreak
        let weeklyStreak = max(0, snapshot.weeklyStreak)

        return VStack(alignment: .leading, spacing: 1) {
            if activeStreak != .none {
                Text(activeStreak.isGold ? "Série dorée" : "Série en cours")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(activeStreak.isGold ? ChronoColorScale.goldAccent : ChronoColorScale.secondaryText)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(activeStreak.isGold ? ChronoColorScale.goldAccent : ChronoColorScale.goalGreen)

                    Text("\(activeStreak.days) \(activeStreak.days > 1 ? "jours" : "jour")")
                        .font(.system(size: 18, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(activeStreak.isGold ? ChronoColorScale.goldAccent : ChronoColorScale.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Text("\(weeklyStreak) sem. • \(goldCount) \(goldCount > 1 ? "dorés" : "doré")")
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            } else {
                Text("Séries")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)

                Text("\(weeklyStreak) sem.")
                    .font(.system(size: 18, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text("\(goldCount) \(goldCount > 1 ? "jours dorés" : "jour doré")")
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(goldCount > 0 ? ChronoColorScale.goldAccent : ChronoColorScale.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }

    // MARK: - 7-Day Breakdown

    private func weeklyBreakdownSection(week: ResolvedWeek, goals: UserGoals) -> some View {
        let safeDaily = max(1, goals.dailyGoal)
        let safeGold = max(safeDaily + 1, goals.goldGoal)
        let goalTickRatio = min(max(Double(safeDaily) / Double(safeGold), 0.0), 1.0)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Jour par jour")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text("Repère \(compactGoal(safeDaily)) • Or \(compactGoal(safeGold))")
                    .font(.system(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.tertiaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            VStack(spacing: 3) {
                ForEach(week.days) { day in
                    dayRow(day: day, goalTickRatio: goalTickRatio, goals: goals)
                }
            }
        }
    }

    private func dayRow(day: WidgetWeekDay, goalTickRatio: Double, goals: UserGoals) -> some View {
        let safeSteps = max(0, day.steps)
        let isEmptyFuture = day.isFuture && safeSteps == 0
        let trackHeight: CGFloat = day.isToday ? 7 : 5.5

        return HStack(spacing: 8) {
            Group {
                if day.isToday {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(todayAccentColor(for: day.tier))
                            .frame(width: 4.5, height: 4.5)

                        Text(day.shortLabel)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(ChronoColorScale.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                } else {
                    Text(day.shortLabel)
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(isEmptyFuture ? ChronoColorScale.tertiaryText : ChronoColorScale.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(width: 34, alignment: .leading)

            GeometryReader { proxy in
                let width = max(0, proxy.size.width)
                let clampedRatio = day.barRatioToGold.isFinite
                    ? min(max(day.barRatioToGold, 0.0), 1.0)
                    : 0.0
                let rawFillWidth = width * CGFloat(clampedRatio)
                let tickOffset = width * CGFloat(goalTickRatio)
                let fillWidth = safeSteps > 0 ? min(width, max(trackHeight, rawFillWidth)) : 0
                let tickX = min(max(0, tickOffset - 0.5), max(0, width - 1))
                let tickCovered = !isEmptyFuture && fillWidth >= tickOffset

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(isEmptyFuture ? 0.05 : (day.isToday ? 0.12 : 0.08)))
                        .frame(height: trackHeight)

                    if !isEmptyFuture && safeSteps > 0 {
                        barFill(for: day, goals: goals)
                            .frame(width: fillWidth, height: trackHeight)
                    }

                    Rectangle()
                        .fill(
                            tickCovered
                                ? ChronoColorScale.background.opacity(0.65)
                                : Color.white.opacity(isEmptyFuture ? 0.14 : (day.isToday ? 0.36 : 0.28))
                        )
                        .frame(width: 1, height: 10)
                        .offset(x: tickX)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            .frame(height: 11)

            HStack(spacing: 4) {
                if day.usedJoker && day.tier == .inProgress {
                    Image(systemName: "shield.fill")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(ChronoColorScale.jokerViolet)
                }

                Text(isEmptyFuture ? "—" : ChronoColorScale.formatSteps(safeSteps))
                    .font(.system(size: 11.5, weight: stepCountWeight(for: day)))
                    .monospacedDigit()
                    .foregroundStyle(stepCountColor(for: day, isEmptyFuture: isEmptyFuture))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(minWidth: 62, alignment: .trailing)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, day.isToday ? 5 : 2)
        .background {
            if day.isToday {
                todayRowBackground(for: day.tier)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(dayAccessibilityLabel(for: day, isEmptyFuture: isEmptyFuture))
    }

    @ViewBuilder
    private func barFill(for day: WidgetWeekDay, goals: UserGoals) -> some View {
        switch day.tier {
        case .goldReached:
            Capsule()
                .fill(ChronoColorScale.goldGradient)
        case .goalReached:
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [ChronoColorScale.goalGreen, ChronoColorScale.goldMid],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        case .inProgress:
            let mainRatio = StepMetricsEngine.dailyProgress(
                steps: max(0, day.steps),
                goals: goals
            ).mainRatio
            Capsule()
                .fill(ChronoColorScale.progressColor(for: mainRatio))
        }
    }

    @ViewBuilder
    private func todayRowBackground(for tier: DailyTier) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        switch tier {
        case .goldReached:
            shape
                .fill(ChronoColorScale.goldAccent.opacity(0.20))
                .overlay(
                    shape.strokeBorder(ChronoColorScale.goldAccent.opacity(0.75), lineWidth: 1.25)
                )
        case .goalReached:
            shape
                .fill(ChronoColorScale.goalGreen.opacity(0.18))
                .overlay(
                    shape.strokeBorder(ChronoColorScale.goalGreen.opacity(0.68), lineWidth: 1.25)
                )
        case .inProgress:
            shape
                .fill(
                    LinearGradient(
                        colors: [ChronoColorScale.goldAccent.opacity(0.16), ChronoColorScale.surfaceElevated],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .overlay(
                    shape.strokeBorder(ChronoColorScale.goldAccent.opacity(0.62), lineWidth: 1.25)
                )
        }
    }

    // MARK: - Footer

    private func footerRow(week: ResolvedWeek) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text("Total \(ChronoColorScale.formatSteps(week.totalSteps)) pas")
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                Image(systemName: "map")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(ChronoColorScale.tertiaryText)

                Text(ChronoColorScale.formatKilometers(week.totalDistanceMeters))
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Total de la semaine \(ChronoColorScale.formatSteps(week.totalSteps)) pas, \(ChronoColorScale.formatKilometers(week.totalDistanceMeters))"
        )
    }

    // MARK: - Styling Helpers

    private var hairlineHorizontal: some View {
        Rectangle()
            .fill(ChronoColorScale.hairline)
            .frame(height: 1)
    }

    private func todayAccentColor(for tier: DailyTier) -> Color {
        switch tier {
        case .goldReached, .inProgress:
            return ChronoColorScale.goldAccent
        case .goalReached:
            return ChronoColorScale.goalGreen
        }
    }

    private func stepCountWeight(for day: WidgetWeekDay) -> Font.Weight {
        if day.isToday {
            return .bold
        }
        return day.tier != .inProgress ? .semibold : .regular
    }

    private func stepCountColor(for day: WidgetWeekDay, isEmptyFuture: Bool) -> Color {
        if isEmptyFuture {
            return ChronoColorScale.tertiaryText
        }
        switch day.tier {
        case .goldReached:
            return ChronoColorScale.goldAccent
        case .goalReached:
            return ChronoColorScale.goalGreen
        case .inProgress:
            return day.isToday ? ChronoColorScale.primaryText : ChronoColorScale.secondaryText
        }
    }

    private func compactGoal(_ goal: Int) -> String {
        if goal >= 1_000 && goal % 1_000 == 0 {
            return "\(goal / 1_000)k"
        }
        return ChronoColorScale.formatSteps(goal)
    }

    // MARK: - Accessibility

    private func metricsAccessibilitySummary(week: ResolvedWeek, goals: UserGoals) -> String {
        let weeklyAverage = max(0, snapshot.weeklyAverage)
        let weeklyGoal = max(1, goals.weeklyAverageGoal)
        var parts = ["Moyenne semaine \(ChronoColorScale.formatSteps(weeklyAverage)) pas"]

        if weeklyAverage >= weeklyGoal {
            parts.append("objectif \(ChronoColorScale.formatSteps(weeklyGoal)) validé")
        } else {
            parts.append("reste \(ChronoColorScale.formatSteps(weeklyGoal - weeklyAverage)) par jour")
        }

        if let streakLabel = snapshot.activeStreak.labelText {
            parts.append(streakLabel)
        }
        let weeklyStreak = max(0, snapshot.weeklyStreak)
        parts.append("\(weeklyStreak) \(weeklyStreak > 1 ? "semaines" : "semaine")")
        parts.append("\(week.goldDaysCount) \(week.goldDaysCount > 1 ? "jours dorés" : "jour doré")")
        return parts.joined(separator: ", ")
    }

    private func dayAccessibilityLabel(for day: WidgetWeekDay, isEmptyFuture: Bool) -> String {
        if isEmptyFuture {
            return "\(day.shortLabel), à venir"
        }
        var parts = [
            day.isToday ? "\(day.shortLabel), aujourd'hui" : day.shortLabel,
            "\(ChronoColorScale.formatSteps(max(0, day.steps))) pas"
        ]
        switch day.tier {
        case .goldReached:
            parts.append("jour doré atteint")
        case .goalReached:
            parts.append("objectif atteint")
        case .inProgress:
            break
        }
        if day.usedJoker && day.tier == .inProgress {
            parts.append("joker utilisé")
        }
        return parts.joined(separator: ", ")
    }
}

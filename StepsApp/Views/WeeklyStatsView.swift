import SwiftUI

public struct WeeklyStatsView: View {
    @Bindable var viewModel: StepsViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var inspectedDay: DayBreakdown?
    @State private var inspectedBuckets: [HourlyStepBucket] = []
    @State private var isLoadingInspectedDay: Bool = false

    private static let goalGreen = ChronoColorScale.progressColor(for: 1.0)

    public init(viewModel: StepsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let summary = viewModel.selectedWeekSummary

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                weekHeader(summary: summary)
                    .padding(.horizontal, 15)
                    .padding(.top, 12)
                    .padding(.bottom, 18)

                hairlineHorizontal

                metricsStrip(summary: summary)

                hairlineHorizontal

                weeklyBreakdownSection(summary: summary)
                    .padding(.top, 22)
                    .padding(.bottom, 18)

                hairlineHorizontal

                summaryFooter(summary: summary)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
            }
        }
        .background(ChronoColorScale.background.ignoresSafeArea())
        .refreshable {
            await viewModel.refreshNow()
        }
        .sheet(item: $inspectedDay) { day in
            dayDetailSheet(for: day)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Header

    private func weekHeader(summary: WeekSummary) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    setWeekOffset(viewModel.selectedWeekOffset - 1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(ChronoColorScale.primaryText)
                        .frame(width: 34, height: 34)
                        .background(ChronoColorScale.surface, in: Circle())
                        .overlay(
                            Circle()
                                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
                        )
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Semaine précédente")

                Spacer(minLength: 8)

                VStack(spacing: 3) {
                    Text("Semaine \(summary.weekNumber)")
                        .font(.system(size: 19, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(ChronoColorScale.primaryText)

                    Text(summary.rangeLabel)
                        .font(.system(size: 13))
                        .foregroundStyle(ChronoColorScale.secondaryText)
                }
                .multilineTextAlignment(.center)

                Spacer(minLength: 8)

                let canGoForward = viewModel.selectedWeekOffset < 0
                Button {
                    setWeekOffset(viewModel.selectedWeekOffset + 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(
                            canGoForward
                                ? ChronoColorScale.primaryText
                                : ChronoColorScale.tertiaryText
                        )
                        .frame(width: 34, height: 34)
                        .background(
                            ChronoColorScale.surface.opacity(canGoForward ? 1.0 : 0.45),
                            in: Circle()
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    ChronoColorScale.hairline.opacity(canGoForward ? 1.0 : 0.5),
                                    lineWidth: 1
                                )
                        )
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canGoForward)
                .accessibilityLabel("Semaine suivante")
            }

            if viewModel.selectedWeekOffset < 0 {
                Button {
                    setWeekOffset(0)
                } label: {
                    Text("Revenir")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(ChronoColorScale.goldAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(ChronoColorScale.surface, in: Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
                        )
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Revenir à la semaine en cours")
            }
        }
    }

    // MARK: - Top 2-Column Metrics Strip

    private func metricsStrip(summary: WeekSummary) -> some View {
        HStack(alignment: .top, spacing: 0) {
            averageColumn(summary: summary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 18)
                .padding(.leading, 20)
                .padding(.trailing, 14)

            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(width: 1)

            streaksColumn(summary: summary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 18)
                .padding(.leading, 14)
                .padding(.trailing, 20)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func averageColumn(summary: WeekSummary) -> some View {
        let weeklyGoal = viewModel.goals.weeklyAverageGoal
        let remaining = max(0, weeklyGoal - summary.dailyAverage)

        return VStack(alignment: .leading, spacing: 6) {
            Text("Moyenne sem.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)

            Text(ChronoColorScale.formatSteps(summary.dailyAverage))
                .font(.system(size: 26, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            if summary.isWeeklyGoalMet {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Obj. \(ChronoColorScale.formatSteps(weeklyGoal)) validé")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Self.goalGreen)
            } else {
                Text("Reste \(ChronoColorScale.formatSteps(remaining))/j")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            if summary.previousWeekAverage > 0 {
                deltaRow(delta: summary.deltaFromPreviousWeek)
            }
        }
    }

    private func deltaRow(delta: Int) -> some View {
        let iconName: String
        let text: String
        let color: Color

        if delta > 0 {
            iconName = "arrow.up.right"
            text = "+\(ChronoColorScale.formatSteps(delta)) / sem. préc."
            color = Self.goalGreen
        } else if delta < 0 {
            iconName = "arrow.down.right"
            text = "\(ChronoColorScale.formatSteps(delta)) / sem. préc."
            color = ChronoColorScale.secondaryText
        } else {
            iconName = "minus"
            text = "0 / sem. préc."
            color = ChronoColorScale.secondaryText
        }

        return HStack(spacing: 4) {
            Image(systemName: iconName)
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .font(.system(size: 11))
        .monospacedDigit()
        .foregroundStyle(color)
    }

    private func streaksColumn(summary: WeekSummary) -> some View {
        let streaks = viewModel.streaks

        return VStack(alignment: .leading, spacing: 6) {
            Text("Séries")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(
                            streaks.currentDailyStreak > 0
                                ? ChronoColorScale.goldAccent
                                : ChronoColorScale.tertiaryText
                        )
                    Text("\(streaks.currentDailyStreak)j")
                        .font(.system(size: 26, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(ChronoColorScale.primaryText)
                }

                Text("• \(streaks.currentWeeklyStreak) sem.")
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)

            Text("Records : \(streaks.bestDailyStreak)j / \(streaks.bestWeeklyStreak) sem.")
                .font(.system(size: 12))
                .monospacedDigit()
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            if streaks.currentGoldStreak > 0 || streaks.bestGoldStreak > 0 {
                if streaks.currentGoldStreak > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Série dorée : \(streaks.currentGoldStreak)j (rec. \(streaks.bestGoldStreak)j)")
                            .lineLimit(1)
                            .minimumScaleFactor(0.76)
                    }
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.goldAccent)
                } else {
                    Text("Record doré : \(streaks.bestGoldStreak)j")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(ChronoColorScale.goldAccent.opacity(0.85))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
            }

            HStack(spacing: 4) {
                Image(systemName: "shield")
                    .font(.system(size: 10, weight: .medium))
                Text(jokerStatusText(summary: summary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .font(.system(size: 11))
            .foregroundStyle(
                summary.jokerUsedInWeek
                    ? ChronoColorScale.goldAccent
                    : ChronoColorScale.secondaryText
            )
        }
    }

    private func jokerStatusText(summary: WeekSummary) -> String {
        if summary.jokerUsedInWeek {
            return "Joker utilisé cette sem."
        }
        if viewModel.selectedWeekOffset < 0 {
            return "Aucun joker utilisé"
        }
        let remaining = viewModel.streaks.jokersRemainingThisWeek
        if remaining > 1 {
            return "\(remaining) jokers disponibles"
        }
        return "\(remaining) joker disponible"
    }

    // MARK: - Day-by-Day Horizontal Bars

    private func weeklyBreakdownSection(summary: WeekSummary) -> some View {
        let safeDaily = max(1, viewModel.goals.dailyGoal)
        let safeGold = max(safeDaily + 1, viewModel.goals.goldGoal)
        let goalTickRatio = min(max(Double(safeDaily) / Double(safeGold), 0.0), 1.0)
        let hasInspectableDays = summary.days.contains {
            !$0.isFuture && viewModel.isHourlyAvailable(for: $0.dateKey)
        }

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Jour par jour")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ChronoColorScale.secondaryText)

                Spacer(minLength: 4)

                Text("Repère \(ChronoColorScale.formatSteps(safeDaily)) • Or \(ChronoColorScale.formatSteps(safeGold))")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.tertiaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 20)

            VStack(spacing: 8) {
                ForEach(summary.days) { day in
                    dayRow(
                        day: day,
                        goalTickRatio: goalTickRatio,
                        showChevronSlot: hasInspectableDays
                    )
                }
            }
            .padding(.horizontal, 12)
        }
    }

    @ViewBuilder
    private func dayRow(day: DayBreakdown, goalTickRatio: Double, showChevronSlot: Bool) -> some View {
        let isEmptyFuture = day.isFuture && day.steps == 0
        let canInspect = !day.isFuture && viewModel.isHourlyAvailable(for: day.dateKey)

        let rowContent = HStack(spacing: 12) {
            Text(day.shortLabel)
                .font(.system(size: 13, weight: day.isToday ? .semibold : .regular))
                .foregroundStyle(
                    day.isToday
                        ? ChronoColorScale.primaryText
                        : (isEmptyFuture ? ChronoColorScale.tertiaryText : ChronoColorScale.secondaryText)
                )
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 38, alignment: .leading)

            GeometryReader { proxy in
                let trackHeight: CGFloat = 6
                let width = max(0, proxy.size.width)
                let clampedRatio = day.barRatioToGold.isFinite
                    ? min(max(day.barRatioToGold, 0.0), 1.0)
                    : 0.0
                let rawFillWidth = width * CGFloat(clampedRatio)
                let tickOffset = width * CGFloat(goalTickRatio)
                let fillWidth = day.steps > 0 ? min(width, max(trackHeight, rawFillWidth)) : 0
                let tickX = min(max(0, tickOffset - 0.5), max(0, width - 1))
                let tickCovered = !isEmptyFuture && fillWidth >= tickOffset

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(isEmptyFuture ? 0.05 : 0.08))
                        .frame(height: trackHeight)

                    if !isEmptyFuture && day.steps > 0 {
                        barFill(for: day)
                            .frame(width: fillWidth, height: trackHeight)
                            .animation(
                                reduceMotion ? nil : .easeOut(duration: 0.35),
                                value: clampedRatio
                            )
                    }

                    // Reference tick marking dailyGoal relative to goldGoal.
                    Rectangle()
                        .fill(
                            tickCovered
                                ? ChronoColorScale.background.opacity(0.65)
                                : Color.white.opacity(isEmptyFuture ? 0.14 : 0.28)
                        )
                        .frame(width: 1, height: 10)
                        .offset(x: tickX)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            .frame(height: 10)

            HStack(spacing: 5) {
                if day.usedJoker {
                    Image(systemName: "shield")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ChronoColorScale.goldAccent.opacity(0.85))
                        .accessibilityLabel("Joker utilisé")
                }

                Text(isEmptyFuture ? "—" : ChronoColorScale.formatSteps(day.steps))
                    .font(.system(size: 13, weight: day.isToday || day.tier != .inProgress ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(stepCountColor(for: day, isEmptyFuture: isEmptyFuture))
                    .lineLimit(1)
            }
            .frame(minWidth: 70, alignment: .trailing)

            if showChevronSlot {
                Group {
                    if canInspect {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(ChronoColorScale.tertiaryText)
                    } else {
                        Color.clear
                    }
                }
                .frame(width: 10, alignment: .trailing)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background {
            if day.isToday {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(ChronoColorScale.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
                    )
            }
        }

        if canInspect {
            Button {
                inspectedDay = day
            } label: {
                rowContent
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(dayAccessibilityLabel(for: day, isEmptyFuture: isEmptyFuture))
            .accessibilityHint("Afficher le détail par heure")
        } else {
            rowContent
                .accessibilityElement(children: .combine)
                .accessibilityLabel(dayAccessibilityLabel(for: day, isEmptyFuture: isEmptyFuture))
        }
    }

    @ViewBuilder
    private func barFill(for day: DayBreakdown) -> some View {
        switch day.tier {
        case .goldReached:
            Capsule()
                .fill(ChronoColorScale.goldGradient)
        case .goalReached:
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Self.goalGreen, ChronoColorScale.goldMid],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        case .inProgress:
            let mainRatio = StepMetricsEngine.dailyProgress(
                steps: day.steps,
                goals: viewModel.goals
            ).mainRatio
            Capsule()
                .fill(ChronoColorScale.progressColor(for: mainRatio))
        }
    }

    private func stepCountColor(for day: DayBreakdown, isEmptyFuture: Bool) -> Color {
        if isEmptyFuture {
            return ChronoColorScale.tertiaryText
        }
        switch day.tier {
        case .goldReached:
            return ChronoColorScale.goldAccent
        case .goalReached:
            return Self.goalGreen
        case .inProgress:
            return day.isToday ? ChronoColorScale.primaryText : ChronoColorScale.secondaryText
        }
    }

    private func dayAccessibilityLabel(for day: DayBreakdown, isEmptyFuture: Bool) -> String {
        if isEmptyFuture {
            return "\(day.shortLabel), à venir"
        }
        var parts = [
            day.isToday ? "\(day.shortLabel), aujourd'hui" : day.shortLabel,
            "\(ChronoColorScale.formatSteps(day.steps)) pas"
        ]
        switch day.tier {
        case .goldReached:
            parts.append("jour doré atteint")
        case .goalReached:
            parts.append("objectif atteint")
        case .inProgress:
            break
        }
        if day.usedJoker {
            parts.append("joker utilisé")
        }
        return parts.joined(separator: ", ")
    }

    // MARK: - Day Hourly Detail Sheet

    private func dayDetailSheet(for day: DayBreakdown) -> some View {
        let floors = max(0, day.floorsAscended)
        let floorsText = "\(floors) \(floors > 1 ? "étages" : "étage")"

        return ZStack {
            ChronoColorScale.background
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 12) {
                        Text(formattedDayTitle(for: day.dateKey))
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(ChronoColorScale.primaryText)
                            .lineLimit(1)

                        Spacer(minLength: 8)

                        Button {
                            inspectedDay = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(ChronoColorScale.secondaryText)
                                .frame(width: 30, height: 30)
                                .background(ChronoColorScale.surface, in: Circle())
                                .overlay(
                                    Circle()
                                        .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
                                )
                                .frame(width: 36, height: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Fermer")
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(ChronoColorScale.formatSteps(day.steps)) pas")
                            .font(.system(size: 24, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(ChronoColorScale.stepCountColor(for: day.tier))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Text(tierLabel(for: day.tier))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(tierColor(for: day.tier))
                            .lineLimit(1)
                    }

                    HStack(spacing: 14) {
                        HStack(spacing: 5) {
                            Image(systemName: "map")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(ChronoColorScale.tertiaryText)

                            Text(ChronoColorScale.formatKilometers(day.distanceMeters))
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(ChronoColorScale.secondaryText)
                        }

                        Rectangle()
                            .fill(ChronoColorScale.hairline)
                            .frame(width: 1, height: 12)

                        HStack(spacing: 5) {
                            Image(systemName: "stairs")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(ChronoColorScale.tertiaryText)

                            Text(floorsText)
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(ChronoColorScale.secondaryText)
                        }
                    }
                }

                hairlineHorizontal

                HourlyHistogramView(
                    buckets: inspectedBuckets,
                    isLoading: isLoadingInspectedDay,
                    title: "PAS PAR HEURE",
                    currentHour: day.isToday ? Calendar.current.component(.hour, from: Date()) : nil
                )

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 20)
        }
        .task(id: day.dateKey) {
            inspectedBuckets = day.isToday ? viewModel.todayHourlyBuckets : []
            isLoadingInspectedDay = true
            defer { isLoadingInspectedDay = false }
            let fetched = await viewModel.hourlySteps(for: day.dateKey)
            guard !Task.isCancelled else { return }
            inspectedBuckets = fetched
        }
    }

    private func formattedDayTitle(for dateKey: String) -> String {
        guard let date = DateKey.date(from: dateKey) else { return dateKey }
        let raw = date.formatted(
            .dateTime
                .weekday(.wide)
                .day()
                .month(.wide)
                .locale(Locale(identifier: "fr_FR"))
        )
        return raw.prefix(1).uppercased() + raw.dropFirst()
    }

    private func tierLabel(for tier: DailyTier) -> String {
        switch tier {
        case .goldReached:
            return "Jour doré"
        case .goalReached:
            return "Objectif atteint"
        case .inProgress:
            return "En cours"
        }
    }

    private func tierColor(for tier: DailyTier) -> Color {
        switch tier {
        case .goldReached:
            return ChronoColorScale.goldAccent
        case .goalReached:
            return Self.goalGreen
        case .inProgress:
            return ChronoColorScale.secondaryText
        }
    }

    // MARK: - Summary Footer

    private func summaryFooter(summary: WeekSummary) -> some View {
        let bestDay = summary.days
            .filter { !$0.isFuture && $0.steps > 0 }
            .max(by: { $0.steps < $1.steps })

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                footerStat(
                    label: "Total semaine",
                    value: "\(ChronoColorScale.formatSteps(summary.totalSteps)) pas",
                    valueColor: ChronoColorScale.primaryText
                )

                footerStat(
                    label: "Jours dorés",
                    value: "\(summary.goldDaysCount)",
                    valueColor: summary.goldDaysCount > 0
                        ? ChronoColorScale.goldAccent
                        : ChronoColorScale.secondaryText
                )

                if let bestDay {
                    footerStat(
                        label: "Meilleur jour",
                        value: ChronoColorScale.formatSteps(bestDay.steps),
                        detail: bestDay.shortLabel,
                        valueColor: ChronoColorScale.primaryText
                    )
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "map")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ChronoColorScale.tertiaryText)

                Text("\(ChronoColorScale.formatKilometers(summary.totalDistanceMeters)) parcourus sur la semaine")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
            }

            Text("L'objectif hebdomadaire porte sur la moyenne des jours hors joker.")
                .font(.system(size: 12))
                .foregroundStyle(ChronoColorScale.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func footerStat(
        label: String,
        value: String,
        detail: String? = nil,
        valueColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(ChronoColorScale.secondaryText)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if let detail {
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(ChronoColorScale.tertiaryText)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Helpers

    private var hairlineHorizontal: some View {
        Rectangle()
            .fill(ChronoColorScale.hairline)
            .frame(height: 1)
    }

    private func setWeekOffset(_ newOffset: Int) {
        if reduceMotion {
            viewModel.setSelectedWeekOffset(newOffset)
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                viewModel.setSelectedWeekOffset(newOffset)
            }
        }
    }
}

import Observation
import SwiftUI

public struct StatisticsView: View {
    @Bindable var viewModel: StepsViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedDateKey: String?
    @State private var hourlySheetCell: CalendarDayCell?
    @State private var inspectedBuckets: [HourlyStepBucket] = []
    @State private var isLoadingHourly: Bool = false

    private static let weekdayHeaders = ["L", "M", "M", "J", "V", "S", "D"]
    private static let dayCellHeight: CGFloat = 46
    private static let dayBadgeDiameter: CGFloat = 36
    private static let outerRingDiameter: CGFloat = 42

    public init(viewModel: StepsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let summary = viewModel.selectedMonthCalendar
        let activeCell = resolvedActiveCell(in: summary)

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                monthHeader(summary: summary)
                    .padding(.horizontal, 15)
                    .padding(.top, 12)
                    .padding(.bottom, 18)

                hairlineHorizontal

                monthMetricsStrip(summary: summary)

                hairlineHorizontal

                calendarPlate(summary: summary)
                    .padding(.horizontal, 16)
                    .padding(.top, 20)

                calendarLegend
                    .padding(.horizontal, 20)
                    .padding(.top, 14)

                dayDetailSection(activeCell: activeCell)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 22)

                hairlineHorizontal

                monthlyFooter(summary: summary)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
            }
        }
        .background(ChronoColorScale.background.ignoresSafeArea())
        .refreshable {
            await viewModel.refreshNow()
        }
        .sheet(item: $hourlySheetCell) { cell in
            hourlyDetailSheet(for: cell)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Month Header

    private func monthHeader(summary: CalendarMonthSummary) -> some View {
        let canGoForward = viewModel.selectedMonthOffset < 0
        let goalDays = summary.goalDaysCount
        let subtitle = "\(goalDays) \(goalDays > 1 ? "jours validés" : "jour validé")"

        return VStack(spacing: 8) {
            HStack(spacing: 12) {
                monthNavButton(
                    systemImage: "chevron.left",
                    enabled: true,
                    accessibilityLabel: "Mois précédent"
                ) {
                    setMonthOffset(viewModel.selectedMonthOffset - 1)
                }

                Spacer(minLength: 8)

                VStack(spacing: 3) {
                    Text(summary.monthTitle)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(ChronoColorScale.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Text(subtitle)
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(ChronoColorScale.secondaryText)
                        .lineLimit(1)
                }
                .multilineTextAlignment(.center)

                Spacer(minLength: 8)

                monthNavButton(
                    systemImage: "chevron.right",
                    enabled: canGoForward,
                    accessibilityLabel: "Mois suivant"
                ) {
                    setMonthOffset(viewModel.selectedMonthOffset + 1)
                }
            }

            if canGoForward {
                Button {
                    setMonthOffset(0)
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
                .accessibilityLabel("Revenir au mois en cours")
            }
        }
    }

    private func monthNavButton(
        systemImage: String,
        enabled: Bool,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(
                    enabled
                        ? ChronoColorScale.primaryText
                        : ChronoColorScale.tertiaryText
                )
                .frame(width: 34, height: 34)
                .background(
                    ChronoColorScale.surface.opacity(enabled ? 1.0 : 0.45),
                    in: Circle()
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            ChronoColorScale.hairline.opacity(enabled ? 1.0 : 0.5),
                            lineWidth: 1
                        )
                )
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(accessibilityLabel)
    }

    // MARK: - 3-Column Month KPI Strip

    private func monthMetricsStrip(summary: CalendarMonthSummary) -> some View {
        HStack(alignment: .top, spacing: 0) {
            validatedKpiColumn(summary: summary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
                .padding(.leading, 18)
                .padding(.trailing, 10)

            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(width: 1)

            bestStreakKpiColumn(summary: summary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
                .padding(.horizontal, 10)

            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(width: 1)

            jokersKpiColumn(summary: summary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
                .padding(.leading, 10)
                .padding(.trailing, 18)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func validatedKpiColumn(summary: CalendarMonthSummary) -> some View {
        let sublabel: String
        let sublabelColor: Color
        if summary.goldDaysCount > 0 {
            sublabel = "\(summary.goldDaysCount) \(summary.goldDaysCount > 1 ? "dorés" : "doré")"
            sublabelColor = ChronoColorScale.goldAccent
        } else {
            sublabel = "sur \(summary.elapsedDaysCount)j"
            sublabelColor = ChronoColorScale.secondaryText
        }

        return VStack(alignment: .leading, spacing: 5) {
            Text("Validés")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)

            Text("\(summary.goalDaysCount)")
                .font(.system(size: 24, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(
                    summary.goalDaysCount > 0
                        ? ChronoColorScale.goalGreen
                        : ChronoColorScale.primaryText
                )
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(sublabel)
                .font(.system(size: 11, weight: summary.goldDaysCount > 0 ? .medium : .regular))
                .monospacedDigit()
                .foregroundStyle(sublabelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
    }

    private func bestStreakKpiColumn(summary: CalendarMonthSummary) -> some View {
        let hasGoldStreak = summary.bestGoldStreakInMonth > 0
        let flameColor: Color
        if hasGoldStreak {
            flameColor = ChronoColorScale.goldAccent
        } else if summary.bestStreakInMonth > 0 {
            flameColor = ChronoColorScale.goalGreen
        } else {
            flameColor = ChronoColorScale.tertiaryText
        }

        let sublabel: String
        let sublabelColor: Color
        if hasGoldStreak {
            sublabel = "Dorée : \(summary.bestGoldStreakInMonth)j"
            sublabelColor = ChronoColorScale.goldAccent
        } else {
            sublabel = viewModel.selectedMonthOffset == 0
                ? "En cours : \(viewModel.streaks.currentDailyStreak)j"
                : "Sur le mois"
            sublabelColor = ChronoColorScale.secondaryText
        }

        return VStack(alignment: .leading, spacing: 5) {
            Text("Série max")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)

            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(flameColor)

                Text("\(summary.bestStreakInMonth)j")
                    .font(.system(size: 24, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)

            Text(sublabel)
                .font(.system(size: 11, weight: hasGoldStreak ? .medium : .regular))
                .monospacedDigit()
                .foregroundStyle(sublabelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .accessibilityElement(children: .combine)
    }

    private func jokersKpiColumn(summary: CalendarMonthSummary) -> some View {
        let hasJokers = summary.jokerDaysCount > 0
        let sublabel = hasJokers
            ? (summary.jokerDaysCount > 1 ? "jours sauvés" : "jour sauvé")
            : "Aucun utilisé"

        return VStack(alignment: .leading, spacing: 5) {
            Text("Jokers")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)

            HStack(spacing: 4) {
                Image(systemName: "shield.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(
                        hasJokers
                            ? ChronoColorScale.jokerViolet
                            : ChronoColorScale.tertiaryText
                    )

                Text("\(summary.jokerDaysCount)")
                    .font(.system(size: 24, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)

            Text(sublabel)
                .font(.system(size: 11))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Hero Monthly Calendar Plate

    private func calendarPlate(summary: CalendarMonthSummary) -> some View {
        VStack(spacing: 10) {
            weekdayHeaderRow

            VStack(spacing: 10) {
                ForEach(Array(summary.weeks.enumerated()), id: \.offset) { _, week in
                    calendarWeekRow(week: week)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(ChronoColorScale.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        )
    }

    private var weekdayHeaderRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(Self.weekdayHeaders.enumerated()), id: \.offset) { _, label in
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ChronoColorScale.tertiaryText)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private func calendarWeekRow(week: [CalendarDayCell]) -> some View {
        HStack(spacing: 0) {
            ForEach(week) { cell in
                calendarDayCell(cell)
            }
        }
    }

    @ViewBuilder
    private func calendarDayCell(_ cell: CalendarDayCell) -> some View {
        if !cell.isInMonth || cell.dayNumber == nil {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Self.dayCellHeight)
                .accessibilityHidden(true)
        } else {
            let isExplicitlySelected = cell.dateKey != nil && selectedDateKey == cell.dateKey
            let visual = dayCellVisual(cell, isSelected: isExplicitlySelected)

            if cell.status == .future {
                visual
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(dayAccessibilityLabel(for: cell))
            } else {
                Button {
                    selectDay(cell)
                } label: {
                    visual
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(dayAccessibilityLabel(for: cell))
                .accessibilityValue(isExplicitlySelected ? "Sélectionné" : "")
                .accessibilityHint("Afficher le détail du jour")
            }
        }
    }

    private func dayCellVisual(_ cell: CalendarDayCell, isSelected: Bool) -> some View {
        ZStack {
            if cell.status.isStreakParticipating {
                streakConnectorLayer(for: cell)
            }

            dayBadgeLayer(for: cell)

            if cell.isToday || isSelected {
                selectionRing(for: cell, isSelected: isSelected)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.dayCellHeight)
    }

    private func streakConnectorLayer(for cell: CalendarDayCell) -> some View {
        let normalTint = cell.status == .jokerSaved
            ? ChronoColorScale.jokerVioletSoft
            : ChronoColorScale.goalGreen

        return HStack(spacing: 0) {
            connectorHalf(
                kind: cell.leadingLinkKind,
                normalTint: normalTint,
                isSolid: cell.connectsLeadingInRow,
                isFading: cell.wrapsFromPreviousRow,
                fadeFromLeading: true
            )

            connectorHalf(
                kind: cell.trailingLinkKind,
                normalTint: normalTint,
                isSolid: cell.connectsTrailingInRow,
                isFading: cell.wrapsToNextRow,
                fadeFromLeading: false
            )
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func connectorHalf(
        kind: CalendarStreakLinkKind,
        normalTint: Color,
        isSolid: Bool,
        isFading: Bool,
        fadeFromLeading: Bool
    ) -> some View {
        let start: UnitPoint = fadeFromLeading ? .leading : .trailing
        let end: UnitPoint = fadeFromLeading ? .trailing : .leading

        switch kind {
        case .none:
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 22)

        case .gold:
            if isSolid {
                ZStack {
                    Rectangle()
                        .fill(ChronoColorScale.goldAccent.opacity(0.24))
                        .frame(height: 22)

                    Rectangle()
                        .fill(ChronoColorScale.goldGradient)
                        .opacity(0.95)
                        .frame(height: 3)
                }
                .frame(maxWidth: .infinity)
            } else if isFading {
                ZStack {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, ChronoColorScale.goldAccent.opacity(0.24)],
                                startPoint: start,
                                endPoint: end
                            )
                        )
                        .frame(height: 22)

                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, ChronoColorScale.goldLight],
                                startPoint: start,
                                endPoint: end
                            )
                        )
                        .frame(height: 3)
                }
                .frame(maxWidth: .infinity)
            } else {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 22)
            }

        case .normal:
            if isSolid {
                ZStack {
                    Rectangle()
                        .fill(normalTint.opacity(0.16))
                        .frame(height: 22)

                    Rectangle()
                        .fill(normalTint.opacity(0.55))
                        .frame(height: 2)
                }
                .frame(maxWidth: .infinity)
            } else if isFading {
                ZStack {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, normalTint.opacity(0.16)],
                                startPoint: start,
                                endPoint: end
                            )
                        )
                        .frame(height: 22)

                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, normalTint.opacity(0.55)],
                                startPoint: start,
                                endPoint: end
                            )
                        )
                        .frame(height: 2)
                }
                .frame(maxWidth: .infinity)
            } else {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 22)
            }
        }
    }

    @ViewBuilder
    private func dayBadgeLayer(for cell: CalendarDayCell) -> some View {
        let numberText = "\(cell.dayNumber ?? 0)"

        ZStack {
            // Opaque backing keeps the streak connector from bleeding through translucent badges.
            if cell.status.isStreakParticipating {
                Circle()
                    .fill(ChronoColorScale.surface)
                    .frame(width: Self.dayBadgeDiameter, height: Self.dayBadgeDiameter)
            }

            switch cell.status {
            case .goldReached:
                Circle()
                    .fill(ChronoColorScale.goldGradient)
                    .overlay(
                        Circle()
                            .strokeBorder(ChronoColorScale.goldLight.opacity(0.45), lineWidth: 0.75)
                    )
                    .frame(width: Self.dayBadgeDiameter, height: Self.dayBadgeDiameter)

                Text(numberText)
                    .font(.system(size: 13, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.background)

            case .goalReached:
                Circle()
                    .fill(ChronoColorScale.goalGreen.opacity(0.30))
                    .overlay(
                        Circle()
                            .strokeBorder(ChronoColorScale.goalGreen, lineWidth: 1.5)
                    )
                    .frame(width: Self.dayBadgeDiameter, height: Self.dayBadgeDiameter)

                Text(numberText)
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)

            case .jokerSaved:
                Circle()
                    .fill(ChronoColorScale.jokerViolet.opacity(0.22))
                    .overlay(
                        Circle()
                            .strokeBorder(ChronoColorScale.jokerViolet, lineWidth: 1.5)
                    )
                    .frame(width: Self.dayBadgeDiameter, height: Self.dayBadgeDiameter)

                Text(numberText)
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)

                Image(systemName: "shield.fill")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 14, height: 14)
                    .background(ChronoColorScale.jokerViolet, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(ChronoColorScale.surface, lineWidth: 1.5)
                    )
                    .offset(x: 12, y: 12)

            case .missed:
                Circle()
                    .fill(ChronoColorScale.surfaceElevated.opacity(0.75))
                    .frame(width: Self.dayBadgeDiameter, height: Self.dayBadgeDiameter)

                Text(numberText)
                    .font(.system(size: 13, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)

            case .empty:
                Text(numberText)
                    .font(.system(size: 13, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.tertiaryText)

            case .future:
                Text(numberText)
                    .font(.system(size: 13, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.tertiaryText.opacity(0.42))
            }
        }
        .frame(width: Self.dayBadgeDiameter, height: Self.dayBadgeDiameter)
    }

    private func selectionRing(for cell: CalendarDayCell, isSelected: Bool) -> some View {
        let strokeColor: Color
        let lineWidth: CGFloat

        if isSelected && !cell.isToday {
            strokeColor = ChronoColorScale.goldAccent
            lineWidth = 1.5
        } else if isSelected && cell.isToday {
            strokeColor = cell.status == .goldReached ? ChronoColorScale.goldLight : ChronoColorScale.goldAccent
            lineWidth = 1.5
        } else {
            strokeColor = cell.status == .goldReached
                ? ChronoColorScale.goldLight
                : ChronoColorScale.primaryText.opacity(0.85)
            lineWidth = 1.25
        }

        return Circle()
            .strokeBorder(strokeColor, lineWidth: lineWidth)
            .frame(width: Self.outerRingDiameter, height: Self.outerRingDiameter)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - Compact Legend Row

    private var calendarLegend: some View {
        VStack(spacing: 7) {
            HStack(spacing: 14) {
                legendItem(label: "Objectif") {
                    Circle()
                        .fill(ChronoColorScale.goalGreen.opacity(0.35))
                        .overlay(
                            Circle()
                                .strokeBorder(ChronoColorScale.goalGreen, lineWidth: 1.2)
                        )
                        .frame(width: 9, height: 9)
                }

                legendItem(label: "Jour doré") {
                    Circle()
                        .fill(ChronoColorScale.goldGradient)
                        .frame(width: 9, height: 9)
                }

                legendItem(label: "Joker") {
                    Image(systemName: "shield.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ChronoColorScale.jokerViolet)
                        .accessibilityHidden(true)
                }
            }

            HStack(spacing: 16) {
                legendItem(label: "Série") {
                    Capsule()
                        .fill(ChronoColorScale.goalGreen)
                        .frame(width: 18, height: 3)
                }

                legendItem(label: "Série dorée") {
                    Capsule()
                        .fill(ChronoColorScale.goldGradient)
                        .frame(width: 18, height: 3.5)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func legendItem<Symbol: View>(label: String, @ViewBuilder symbol: () -> Symbol) -> some View {
        HStack(spacing: 5) {
            symbol()
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }

    // MARK: - Selected Day Detail Card

    @ViewBuilder
    private func dayDetailSection(activeCell: CalendarDayCell?) -> some View {
        if let cell = activeCell {
            dayDetailCard(for: cell)
        } else {
            Text("Touchez un jour pour afficher son détail.")
                .font(.system(size: 13))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ChronoColorScale.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
                )
        }
    }

    private func dayDetailCard(for cell: CalendarDayCell) -> some View {
        let floors = max(0, cell.floorsAscended)
        let floorsText = "\(floors) \(floors > 1 ? "étages" : "étage")"
        let canInspectHourly = cell.dateKey.map { viewModel.isHourlyAvailable(for: $0) } ?? false

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text(cell.dateKey.map { formattedDayTitle(for: $0) } ?? "")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Spacer(minLength: 4)

                statusBadge(for: cell)
                    .fixedSize(horizontal: true, vertical: false)
            }

            HStack(alignment: .center, spacing: 12) {
                Text("\(ChronoColorScale.formatSteps(cell.steps)) pas")
                    .font(.system(size: 24, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(dayStepCountColor(for: cell.status))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 4)

                if canInspectHourly {
                    Button {
                        hourlySheetCell = cell
                    } label: {
                        HStack(spacing: 4) {
                            Text("Voir par heure")
                                .font(.system(size: 12, weight: .semibold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(ChronoColorScale.goldAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(ChronoColorScale.surfaceElevated, in: Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
                        )
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Voir les pas par heure")
                }
            }

            dayMetricsRow(distanceMeters: cell.distanceMeters, floorsText: floorsText)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ChronoColorScale.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        )
    }

    private func dayMetricsRow(distanceMeters: Double, floorsText: String) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 5) {
                Image(systemName: "map")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ChronoColorScale.tertiaryText)

                Text(ChronoColorScale.formatKilometers(distanceMeters))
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

    private func statusBadge(for cell: CalendarDayCell) -> some View {
        let info = statusMetadata(for: cell)

        return HStack(spacing: 4) {
            if let icon = info.icon {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .semibold))
            }
            Text(info.label)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(info.foreground)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(info.background, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(info.border, lineWidth: 0.75)
        )
    }

    private func statusMetadata(for cell: CalendarDayCell) -> (
        label: String,
        icon: String?,
        foreground: Color,
        background: Color,
        border: Color
    ) {
        switch cell.status {
        case .goldReached:
            return (
                label: "Jour doré",
                icon: nil,
                foreground: ChronoColorScale.goldAccent,
                background: ChronoColorScale.goldAccent.opacity(0.14),
                border: ChronoColorScale.goldAccent.opacity(0.35)
            )
        case .goalReached:
            return (
                label: "Objectif atteint",
                icon: nil,
                foreground: ChronoColorScale.goalGreen,
                background: ChronoColorScale.goalGreen.opacity(0.14),
                border: ChronoColorScale.goalGreen.opacity(0.35)
            )
        case .jokerSaved:
            return (
                label: cell.isAutoJoker ? "Joker auto" : "Sauvé par joker",
                icon: "shield.fill",
                foreground: ChronoColorScale.jokerViolet,
                background: ChronoColorScale.jokerViolet.opacity(0.16),
                border: ChronoColorScale.jokerViolet.opacity(0.40)
            )
        case .missed, .empty:
            return (
                label: cell.isToday ? "En cours" : "Sous l'objectif",
                icon: nil,
                foreground: ChronoColorScale.secondaryText,
                background: ChronoColorScale.surfaceElevated,
                border: ChronoColorScale.hairline
            )
        case .future:
            return (
                label: "À venir",
                icon: nil,
                foreground: ChronoColorScale.tertiaryText,
                background: ChronoColorScale.surfaceElevated.opacity(0.6),
                border: ChronoColorScale.hairline
            )
        }
    }

    private func dayStepCountColor(for status: CalendarDayStatus) -> Color {
        switch status {
        case .goldReached:
            return ChronoColorScale.goldAccent
        case .goalReached:
            return ChronoColorScale.goalGreen
        case .jokerSaved, .missed, .empty, .future:
            return ChronoColorScale.primaryText
        }
    }

    // MARK: - Hourly Detail Sheet

    private func hourlyDetailSheet(for cell: CalendarDayCell) -> some View {
        let floors = max(0, cell.floorsAscended)
        let floorsText = "\(floors) \(floors > 1 ? "étages" : "étage")"
        let info = statusMetadata(for: cell)

        return ZStack {
            ChronoColorScale.background
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 12) {
                        Text(cell.dateKey.map { formattedDayTitle(for: $0) } ?? "")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(ChronoColorScale.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        Spacer(minLength: 8)

                        Button {
                            hourlySheetCell = nil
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
                        Text("\(ChronoColorScale.formatSteps(cell.steps)) pas")
                            .font(.system(size: 24, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(dayStepCountColor(for: cell.status))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        HStack(spacing: 4) {
                            if let icon = info.icon {
                                Image(systemName: icon)
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            Text(info.label)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(info.foreground)
                    }

                    dayMetricsRow(distanceMeters: cell.distanceMeters, floorsText: floorsText)
                }

                hairlineHorizontal

                HourlyHistogramView(
                    buckets: inspectedBuckets,
                    isLoading: isLoadingHourly,
                    title: "PAS PAR HEURE",
                    currentHour: cell.isToday ? Calendar.current.component(.hour, from: Date()) : nil
                )

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 20)
        }
        .task(id: cell.dateKey) {
            guard let dateKey = cell.dateKey else { return }
            inspectedBuckets = cell.isToday ? viewModel.todayHourlyBuckets : []
            isLoadingHourly = true
            defer { isLoadingHourly = false }
            let fetched = await viewModel.hourlySteps(for: dateKey)
            guard !Task.isCancelled else { return }
            inspectedBuckets = fetched
        }
    }

    // MARK: - Discrete Monthly Footer

    private func monthlyFooter(summary: CalendarMonthSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                footerStat(
                    label: "Total mois",
                    value: "\(ChronoColorScale.formatSteps(summary.totalSteps)) pas",
                    valueColor: ChronoColorScale.primaryText
                )

                footerStat(
                    label: "Moyenne",
                    value: "\(ChronoColorScale.formatSteps(summary.dailyAverage)) pas/j",
                    valueColor: ChronoColorScale.primaryText
                )
            }

            HStack(spacing: 6) {
                Image(systemName: "map")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ChronoColorScale.tertiaryText)

                Text("\(ChronoColorScale.formatKilometers(summary.totalDistanceMeters)) parcourus sur le mois")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.secondaryText)
            }
        }
    }

    private func footerStat(label: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(ChronoColorScale.secondaryText)

            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Helpers

    private var hairlineHorizontal: some View {
        Rectangle()
            .fill(ChronoColorScale.hairline)
            .frame(height: 1)
    }

    private func resolvedActiveCell(in summary: CalendarMonthSummary) -> CalendarDayCell? {
        let allCells = summary.weeks.flatMap { $0 }
        if let selectedDateKey,
           let match = allCells.first(where: {
               $0.isInMonth && $0.dateKey == selectedDateKey && $0.status != .future
           }) {
            return match
        }
        if viewModel.selectedMonthOffset == 0 {
            return allCells.first(where: { $0.isInMonth && $0.isToday })
        }
        return nil
    }

    private func setMonthOffset(_ newOffset: Int) {
        if reduceMotion {
            selectedDateKey = nil
            viewModel.setSelectedMonthOffset(newOffset)
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                selectedDateKey = nil
                viewModel.setSelectedMonthOffset(newOffset)
            }
        }
    }

    private func selectDay(_ cell: CalendarDayCell) {
        guard let dateKey = cell.dateKey, cell.isInMonth, cell.status != .future else { return }
        if reduceMotion {
            selectedDateKey = dateKey
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                selectedDateKey = dateKey
            }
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

    private func dayAccessibilityLabel(for cell: CalendarDayCell) -> String {
        let dateLabel = cell.dateKey.map { formattedDayTitle(for: $0) }
            ?? "Jour \(cell.dayNumber ?? 0)"

        if cell.status == .future {
            return "\(dateLabel), à venir"
        }

        var parts = [cell.isToday ? "\(dateLabel), aujourd'hui" : dateLabel]
        if cell.steps > 0 || cell.status != .empty {
            parts.append("\(ChronoColorScale.formatSteps(cell.steps)) pas")
        }

        switch cell.status {
        case .goldReached:
            parts.append("jour doré atteint")
        case .goalReached:
            parts.append("objectif atteint")
        case .jokerSaved:
            parts.append(cell.isAutoJoker ? "sauvé par joker automatique" : "sauvé par joker")
        case .missed:
            parts.append("sous l'objectif")
        case .empty:
            parts.append("aucune donnée")
        case .future:
            break
        }

        if cell.status.isStreakParticipating {
            if cell.goldStreakLinkLeading || cell.goldStreakLinkTrailing {
                parts.append("fait partie d'une série dorée")
            } else if cell.streakLinkLeading || cell.streakLinkTrailing {
                parts.append("fait partie d'une série")
            }
        }

        return parts.joined(separator: ", ")
    }
}

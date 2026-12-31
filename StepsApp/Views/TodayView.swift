import CoreMotion
import Observation
import SwiftUI
import UIKit

public struct TodayView: View {
    @Bindable var viewModel: StepsViewModel

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(viewModel: StepsViewModel) {
        self.viewModel = viewModel
    }

    private var needsMotionBanner: Bool {
        !viewModel.isStepCountingAvailable
            || viewModel.authorizationStatus == .denied
            || viewModel.authorizationStatus == .restricted
    }

    private var canToggleJoker: Bool {
        viewModel.todayRecord.usedJoker
            || (viewModel.streaks.jokersRemainingThisWeek > 0 && viewModel.dailyProgress.tier == .inProgress)
    }

    private var formattedTodayDate: String {
        let date = DateKey.date(from: viewModel.todayRecord.dateKey) ?? Date()
        let raw = date.formatted(
            .dateTime
                .weekday(.wide)
                .day()
                .month(.wide)
                .locale(Locale(identifier: "fr_FR"))
        )
        return raw.prefix(1).uppercased() + raw.dropFirst()
    }

    public var body: some View {
        ZStack {
            ChronoColorScale.background
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    header

                    if needsMotionBanner {
                        motionAccessBanner
                    }

                    if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                        errorBanner(message: errorMessage)
                    }

                    dialSection

                    metricsGrid

                    hourlySection

                    if let lastSyncedAt = viewModel.lastSyncedAt {
                        footerRow(lastSyncedAt: lastSyncedAt)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .refreshable {
                await viewModel.refreshNow()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("AUJOURD'HUI")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(ChronoColorScale.secondaryText)

                Text(formattedTodayDate)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                Task {
                    await viewModel.refreshNow()
                }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .rotationEffect(.degrees(viewModel.isRefreshing && !reduceMotion ? 360 : 0))
                    .animation(
                        viewModel.isRefreshing && !reduceMotion
                            ? .linear(duration: 0.85).repeatForever(autoreverses: false)
                            : .easeOut(duration: 0.2),
                        value: viewModel.isRefreshing
                    )
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.06)))
                    .overlay(Circle().strokeBorder(ChronoColorScale.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isRefreshing)
            .accessibilityLabel("Actualiser les pas")
        }
    }

    private var motionAccessBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(
                viewModel.isStepCountingAvailable
                    ? "Accès aux données de mouvement refusé. Autorisez Mouvements et forme dans Réglages pour suivre vos pas."
                    : "Le compteur de pas n'est pas disponible sur cet appareil."
            )
            .font(.system(size: 13))
            .foregroundStyle(ChronoColorScale.primaryText)
            .fixedSize(horizontal: false, vertical: true)

            if viewModel.isStepCountingAvailable {
                Button("Ouvrir Réglages") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(ChronoColorScale.goldAccent)
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ChronoColorScale.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        )
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(ChronoColorScale.goldAccent)
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ChronoColorScale.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        )
    }

    private var dialSection: some View {
        VStack(spacing: 14) {
            ChronoDialView(
                steps: viewModel.todayRecord.steps,
                dailyGoal: viewModel.goals.dailyGoal,
                goldGoal: viewModel.goals.goldGoal,
                showCenterLabels: true,
                compact: false,
                showPercentageInCenter: true
            )
            .frame(maxWidth: 260)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)

            Text(statusLineText)
                .font(.system(size: 14, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(statusLineColor)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            quickMetricsStrip
        }
    }

    private var quickMetricsStrip: some View {
        let distanceText = ChronoColorScale.formatKilometers(viewModel.todayRecord.distanceMeters)
        let floors = max(0, viewModel.todayRecord.floorsAscended)
        let floorsText = "\(floors) \(floors > 1 ? "étages" : "étage")"

        return HStack(spacing: 16) {
            HStack(spacing: 6) {
                Image(systemName: "map")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ChronoColorScale.secondaryText)

                Text(distanceText)
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(width: 1, height: 16)

            HStack(spacing: 6) {
                Image(systemName: "stairs")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ChronoColorScale.secondaryText)

                Text(floorsText)
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(
            Capsule()
                .fill(ChronoColorScale.surface)
        )
        .overlay(
            Capsule()
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(distanceText), \(floorsText)")
    }

    private var statusLineText: String {
        let progress = viewModel.dailyProgress
        switch progress.tier {
        case .goldReached:
            return "Jour doré atteint"
        case .goalReached:
            return "Objectif atteint (palier Or : \(ChronoColorScale.formatSteps(viewModel.goals.goldGoal)))"
        case .inProgress:
            return "Reste \(ChronoColorScale.formatSteps(progress.remainingForMain)) pas pour \(ChronoColorScale.formatSteps(viewModel.goals.dailyGoal))"
        }
    }

    private var statusLineColor: Color {
        switch viewModel.dailyProgress.tier {
        case .goldReached:
            return ChronoColorScale.goldAccent
        case .goalReached:
            return ChronoColorScale.goalGreen
        case .inProgress:
            return ChronoColorScale.secondaryText
        }
    }

    private var metricsGrid: some View {
        let streaks = viewModel.streaks
        let weekSummary = viewModel.currentWeekSummary
        let goals = viewModel.goals

        return VStack(spacing: 0) {
            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(height: 1)

            HStack(spacing: 0) {
                metricCell(
                    label: "Série jours",
                    sublabel: streaks.bestGoldStreak > 0
                        ? "Rec. \(streaks.bestDailyStreak)j • Or \(streaks.bestGoldStreak)j"
                        : "Record \(streaks.bestDailyStreak)j",
                    sublabelColor: ChronoColorScale.secondaryText
                ) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(
                                    streaks.currentDailyStreak > 0
                                        ? ChronoColorScale.goldAccent
                                        : ChronoColorScale.tertiaryText
                                )

                            Text("\(streaks.currentDailyStreak)j")
                                .font(.system(size: 22, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(ChronoColorScale.primaryText)
                        }

                        if streaks.currentGoldStreak > 0 {
                            Text("• \(streaks.currentGoldStreak)j or")
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(ChronoColorScale.goldAccent)
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                }
                .padding(.trailing, 14)

                Rectangle()
                    .fill(ChronoColorScale.hairline)
                    .frame(width: 1)

                metricCell(
                    label: "Série semaines",
                    sublabel: "Record \(streaks.bestWeeklyStreak) sem.",
                    sublabelColor: ChronoColorScale.secondaryText
                ) {
                    Text("\(streaks.currentWeeklyStreak) sem.")
                        .font(.system(size: 22, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(ChronoColorScale.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.leading, 14)
            }
            .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(height: 1)

            HStack(spacing: 0) {
                metricCell(
                    label: "Moyenne semaine",
                    sublabel: weekSummary.isWeeklyGoalMet
                        ? "Obj. \(ChronoColorScale.formatSteps(goals.weeklyAverageGoal)) validé"
                        : "Obj. \(ChronoColorScale.formatSteps(goals.weeklyAverageGoal))",
                    sublabelColor: weekSummary.isWeeklyGoalMet
                        ? ChronoColorScale.progressColor(for: 1.0)
                        : ChronoColorScale.secondaryText
                ) {
                    Text(ChronoColorScale.formatSteps(weekSummary.dailyAverage))
                        .font(.system(size: 22, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(ChronoColorScale.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.trailing, 14)

                Rectangle()
                    .fill(ChronoColorScale.hairline)
                    .frame(width: 1)

                jokerCell
                    .padding(.leading, 14)
            }
            .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(ChronoColorScale.hairline)
                .frame(height: 1)
        }
    }

    private func metricCell<Content: View>(
        label: String,
        sublabel: String,
        sublabelColor: Color,
        @ViewBuilder value: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ChronoColorScale.secondaryText)
                .lineLimit(1)

            value()

            Text(sublabel)
                .font(.system(size: 12))
                .monospacedDigit()
                .foregroundStyle(sublabelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 16)
    }

    @ViewBuilder
    private var jokerCell: some View {
        let isActive = viewModel.todayRecord.usedJoker
        let remaining = viewModel.streaks.jokersRemainingThisWeek
        let statusText = isActive ? "Actif aujourd'hui" : "\(remaining) dispo"
        let sublabelText: String = {
            if isActive {
                return "Retirer le joker"
            }
            if remaining > 0 && viewModel.dailyProgress.tier == .inProgress {
                return "Protéger la série"
            }
            if viewModel.dailyProgress.tier != .inProgress {
                return "Objectif déjà atteint"
            }
            return "Aucun joker cette semaine"
        }()

        let cellBody = metricCell(
            label: "Joker",
            sublabel: sublabelText,
            sublabelColor: canToggleJoker ? ChronoColorScale.goldAccent : ChronoColorScale.tertiaryText
        ) {
            HStack(spacing: 6) {
                Image(systemName: "shield")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(
                        isActive
                            ? ChronoColorScale.goldAccent
                            : (remaining > 0 ? ChronoColorScale.secondaryText : ChronoColorScale.tertiaryText)
                    )

                Text(statusText)
                    .font(.system(size: 17, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? ChronoColorScale.goldAccent : ChronoColorScale.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }

        if canToggleJoker {
            Button {
                viewModel.toggleTodayJoker()
            } label: {
                cellBody
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isActive ? "Retire le joker d'aujourd'hui" : "Active le joker pour protéger votre série")
        } else {
            cellBody
        }
    }

    private var hourlySection: some View {
        HourlyHistogramView(
            buckets: viewModel.todayHourlyBuckets,
            isLoading: viewModel.isLoadingTodayHourly,
            title: "ACTIVITÉ PAR HEURE",
            currentHour: Calendar.current.component(.hour, from: Date())
        )
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ChronoColorScale.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        )
    }

    private func footerRow(lastSyncedAt: Date) -> some View {
        Text("Mis à jour à \(formattedTime(lastSyncedAt))")
            .font(.system(size: 12))
            .monospacedDigit()
            .foregroundStyle(ChronoColorScale.tertiaryText)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private func formattedTime(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", components.hour ?? 0, components.minute ?? 0)
    }
}

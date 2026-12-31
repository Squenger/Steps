import AppIntents
import SwiftUI
import WidgetKit

public struct MediumChronoWidgetView: View {
    public let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    private var progress: DailyProgress {
        StepMetricsEngine.dailyProgress(
            steps: max(0, snapshot.todaySteps),
            goals: UserGoals(
                dailyGoal: snapshot.dailyGoal,
                goldGoal: snapshot.goldGoal,
                weeklyAverageGoal: snapshot.weeklyAverageGoal
            )
        )
    }

    public var body: some View {
        let current = progress

        ZStack(alignment: .topTrailing) {
            GeometryReader { proxy in
                let verticalPad: CGFloat = 10
                let dialSize = min(max(116, proxy.size.height - verticalPad * 2), 146)

                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        ChronoDialView(
                            steps: snapshot.todaySteps,
                            dailyGoal: snapshot.dailyGoal,
                            goldGoal: snapshot.goldGoal,
                            showCenterLabels: false,
                            compact: true,
                            showPercentageInCenter: false,
                            tickStyle: .twelveHours,
                            wellColor: ChronoColorScale.dialWell
                        )

                        Text("\(current.percentage)%")
                            .font(.system(size: 18, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(ChronoColorScale.stepCountColor(for: current.tier))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .accessibilityHidden(true)
                    }
                    .frame(width: dialSize, height: dialSize)

                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(ChronoColorScale.formatSteps(max(0, snapshot.todaySteps)))
                                    .font(.system(size: 29, weight: .semibold))
                                    .tracking(-0.9)
                                    .monospacedDigit()
                                    .foregroundStyle(ChronoColorScale.stepCountColor(for: current.tier))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.60)

                                Text("pas")
                                    .font(.system(size: 11.5, weight: .regular))
                                    .foregroundStyle(ChronoColorScale.tertiaryText)
                            }

                            Text(statusText(for: current.tier))
                                .font(.system(size: 11.5, weight: current.tier != .inProgress ? .medium : .regular))
                                .foregroundStyle(statusColor(for: current.tier))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .padding(.trailing, 22)

                        Rectangle()
                            .fill(ChronoColorScale.hairline)
                            .frame(height: 1)

                        subRegisters
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibilitySummary(for: current))
                }
                .padding(.leading, 10)
                .padding(.trailing, 14)
                .padding(.vertical, verticalPad)
                .frame(width: proxy.size.width, height: proxy.size.height)
            }

            Button(intent: RefreshStepsIntent()) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.08), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Actualiser les pas")
            .padding(11)
        }
        .overlay {
            ContainerRelativeShape()
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        }
    }

    @ViewBuilder
    private var subRegisters: some View {
        if snapshot.activeStreak != .none {
            let streak = snapshot.activeStreak

            HStack(alignment: .top, spacing: 11) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(streak.isGold ? "Série dorée" : "Série")
                        .font(.system(size: 10.5))
                        .foregroundStyle(
                            streak.isGold
                                ? ChronoColorScale.goldAccent
                                : ChronoColorScale.secondaryText
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text("\(streak.days) \(streak.days > 1 ? "jours" : "jour")")
                        .font(.system(size: 13.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(
                            streak.isGold
                                ? ChronoColorScale.goldAccent
                                : ChronoColorScale.primaryText
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(ChronoColorScale.hairline)
                    .frame(width: 1)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Moyenne")
                        .font(.system(size: 10.5))
                        .foregroundStyle(ChronoColorScale.secondaryText)
                        .lineLimit(1)

                    Text(ChronoColorScale.formatSteps(max(0, snapshot.weeklyAverage)))
                        .font(.system(size: 13.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(ChronoColorScale.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("Moyenne")
                    .font(.system(size: 10.5))
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .lineLimit(1)

                Text("\(ChronoColorScale.formatSteps(max(0, snapshot.weeklyAverage))) / j")
                    .font(.system(size: 13.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ChronoColorScale.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }

    private func statusText(for tier: DailyTier) -> String {
        switch tier {
        case .goldReached:
            return "Jour doré"
        case .goalReached:
            return "Objectif atteint"
        case .inProgress:
            return "Aujourd'hui"
        }
    }

    private func statusColor(for tier: DailyTier) -> Color {
        switch tier {
        case .goldReached:
            return ChronoColorScale.goldAccent
        case .goalReached:
            return ChronoColorScale.goalGreen
        case .inProgress:
            return ChronoColorScale.secondaryText
        }
    }

    private func accessibilitySummary(for progress: DailyProgress) -> String {
        var parts = [
            "\(ChronoColorScale.formatSteps(max(0, snapshot.todaySteps))) pas",
            statusText(for: progress.tier)
        ]
        if let streakLabel = snapshot.activeStreak.labelText {
            parts.append(streakLabel)
        }
        parts.append("Moyenne semaine \(ChronoColorScale.formatSteps(max(0, snapshot.weeklyAverage)))")
        return parts.joined(separator: ", ")
    }
}

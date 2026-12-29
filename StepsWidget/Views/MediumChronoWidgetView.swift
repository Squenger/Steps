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
        let isGoldReached = current.tier == .goldReached

        ZStack(alignment: .topTrailing) {
            HStack(spacing: 14) {
                ZStack {
                    ChronoDialView(
                        steps: snapshot.todaySteps,
                        dailyGoal: snapshot.dailyGoal,
                        goldGoal: snapshot.goldGoal,
                        showCenterLabels: false,
                        compact: true,
                        showPercentageInCenter: false
                    )

                    Text("\(current.percentage)%")
                        .font(.system(size: 13, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(isGoldReached ? ChronoColorScale.goldAccent : ChronoColorScale.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityHidden(true)
                }
                .frame(width: 96, height: 96)

                VStack(alignment: .leading, spacing: 7) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text(ChronoColorScale.formatSteps(max(0, snapshot.todaySteps)))
                                .font(.system(size: 26, weight: .semibold))
                                .tracking(-0.9)
                                .monospacedDigit()
                                .foregroundStyle(ChronoColorScale.primaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)

                            Text("pas")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(ChronoColorScale.tertiaryText)
                        }
                        .padding(.trailing, 28)

                        Text(statusText(for: current))
                            .font(.system(size: 12, weight: isGoldReached ? .medium : .regular))
                            .monospacedDigit()
                            .foregroundStyle(isGoldReached ? ChronoColorScale.goldAccent : ChronoColorScale.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }

                    Rectangle()
                        .fill(ChronoColorScale.hairline)
                        .frame(height: 1)

                    VStack(alignment: .leading, spacing: 4) {
                        if let streakLabel = snapshot.activeStreak.labelText {
                            HStack(spacing: 4) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(
                                        snapshot.activeStreak.isGold
                                            ? ChronoColorScale.goldAccent
                                            : ChronoColorScale.goalGreen
                                    )

                                Text(streakLabel)
                                    .font(.system(size: 12, weight: snapshot.activeStreak.isGold ? .semibold : .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(
                                        snapshot.activeStreak.isGold
                                            ? ChronoColorScale.goldAccent
                                            : ChronoColorScale.primaryText
                                    )
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.76)
                            }
                        }

                        HStack(spacing: 4) {
                            Text("Moy. sem.")
                                .font(.system(size: 11))
                                .foregroundStyle(ChronoColorScale.secondaryText)

                            Text(ChronoColorScale.formatSteps(max(0, snapshot.weeklyAverage)))
                                .font(.system(size: 11, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(ChronoColorScale.primaryText)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilitySummary(for: current))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Button(intent: RefreshStepsIntent()) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Actualiser les pas")
            .padding(12)
        }
        .overlay {
            ContainerRelativeShape()
                .strokeBorder(
                    isGoldReached
                        ? ChronoColorScale.goldAccent.opacity(0.38)
                        : (snapshot.activeStreak.isGold ? ChronoColorScale.goldAccent.opacity(0.28) : ChronoColorScale.hairline),
                    lineWidth: 1
                )
        }
    }

    private func statusText(for progress: DailyProgress) -> String {
        switch progress.tier {
        case .goldReached:
            return "Jour doré atteint"
        case .goalReached:
            return "Bonus Gold : reste \(ChronoColorScale.formatSteps(progress.remainingForGold))"
        case .inProgress:
            return "Reste \(ChronoColorScale.formatSteps(progress.remainingForMain)) pour \(compactGoal(progress.dailyGoal))"
        }
    }

    private func compactGoal(_ goal: Int) -> String {
        if goal >= 1_000 && goal % 1_000 == 0 {
            return "\(goal / 1_000)k"
        }
        return ChronoColorScale.formatSteps(goal)
    }

    private func accessibilitySummary(for progress: DailyProgress) -> String {
        var parts = [
            "\(ChronoColorScale.formatSteps(max(0, snapshot.todaySteps))) pas",
            statusText(for: progress)
        ]
        if let streakLabel = snapshot.activeStreak.labelText {
            parts.append(streakLabel)
        }
        parts.append("Moyenne semaine \(ChronoColorScale.formatSteps(max(0, snapshot.weeklyAverage)))")
        return parts.joined(separator: ", ")
    }
}

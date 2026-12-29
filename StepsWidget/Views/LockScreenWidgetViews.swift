import SwiftUI
import WidgetKit

private func makeProgress(from snapshot: WidgetSnapshot) -> DailyProgress {
    StepMetricsEngine.dailyProgress(
        steps: snapshot.todaySteps,
        goals: UserGoals(
            dailyGoal: snapshot.dailyGoal,
            goldGoal: snapshot.goldGoal,
            weeklyAverageGoal: snapshot.weeklyAverageGoal
        )
    )
}

private func formatCompactSteps(_ steps: Int) -> String {
    let safe = max(0, steps)
    guard safe >= 1_000 else {
        return "\(safe)"
    }
    let tenths = Int((Double(safe) / 100.0).rounded())
    let whole = tenths / 10
    let fraction = tenths % 10
    return fraction == 0 ? "\(whole)k" : "\(whole),\(fraction)k"
}

public struct AccessoryCircularStepsView: View {
    public let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        let current = makeProgress(from: snapshot)
        let safeSteps = max(0, snapshot.todaySteps)

        Gauge(value: current.mainRatio) {
            Image(systemName: "figure.walk")
        } currentValueLabel: {
            Text(formatCompactSteps(safeSteps))
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .gaugeStyle(.accessoryCircular)
        .accessibilityLabel("\(ChronoColorScale.formatSteps(safeSteps)) pas, \(current.percentage) pour cent")
    }
}

public struct AccessoryRectangularStepsView: View {
    public let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        let current = makeProgress(from: snapshot)
        let safeSteps = max(0, snapshot.todaySteps)

        VStack(alignment: .leading, spacing: 2) {
            Text("PAS")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(ChronoColorScale.formatSteps(safeSteps))
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 4)

                Text("\(current.percentage)%")
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            ProgressView(value: current.mainRatio)

            HStack(spacing: 3) {
                if let compact = snapshot.activeStreak.compactLabelText {
                    Image(systemName: "flame.fill")
                        .font(.caption2)

                    Text(compact)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else {
                    Text("Moy. \(ChronoColorScale.formatSteps(max(0, snapshot.weeklyAverage)))")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public struct AccessoryInlineStepsView: View {
    public let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        let current = makeProgress(from: snapshot)
        let safeSteps = max(0, snapshot.todaySteps)

        Label {
            Text("\(ChronoColorScale.formatSteps(safeSteps)) pas • \(current.percentage)%")
                .monospacedDigit()
        } icon: {
            Image(systemName: "figure.walk")
        }
    }
}

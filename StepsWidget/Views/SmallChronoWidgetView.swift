import AppIntents
import SwiftUI
import WidgetKit

public struct SmallChronoWidgetView: View {
    public let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    private var progress: DailyProgress {
        StepMetricsEngine.dailyProgress(
            steps: snapshot.todaySteps,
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
            ChronoDialView(
                steps: snapshot.todaySteps,
                dailyGoal: snapshot.dailyGoal,
                goldGoal: snapshot.goldGoal,
                showCenterLabels: true,
                compact: true,
                showPercentageInCenter: true
            )
            .padding(14)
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
            .padding(10)
        }
        .overlay {
            ContainerRelativeShape()
                .strokeBorder(
                    isGoldReached ? ChronoColorScale.goldAccent.opacity(0.38) : ChronoColorScale.hairline,
                    lineWidth: 1
                )
        }
    }
}

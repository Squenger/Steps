import AppIntents
import SwiftUI
import WidgetKit

public struct SmallChronoWidgetView: View {
    public let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            ChronoDialView(
                steps: snapshot.todaySteps,
                dailyGoal: snapshot.dailyGoal,
                goldGoal: snapshot.goldGoal,
                showCenterLabels: true,
                compact: true,
                showPercentageInCenter: true,
                wellColor: ChronoColorScale.dialWellDeep
            )
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Button(intent: RefreshStepsIntent()) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(ChronoColorScale.secondaryText)
                    .frame(width: 22, height: 22)
                    .background(Color.white.opacity(0.08), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Actualiser les pas")
            .padding(9)
        }
        .overlay {
            ContainerRelativeShape()
                .strokeBorder(ChronoColorScale.hairline, lineWidth: 1)
        }
    }
}

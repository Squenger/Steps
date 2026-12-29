import SwiftUI
import WidgetKit

struct StepsWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StepsTimelineEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                SmallChronoWidgetView(snapshot: entry.snapshot)
            case .systemMedium:
                MediumChronoWidgetView(snapshot: entry.snapshot)
            case .systemLarge:
                LargeWeeklyWidgetView(snapshot: entry.snapshot)
            case .accessoryCircular:
                AccessoryCircularStepsView(snapshot: entry.snapshot)
            case .accessoryRectangular:
                AccessoryRectangularStepsView(snapshot: entry.snapshot)
            case .accessoryInline:
                AccessoryInlineStepsView(snapshot: entry.snapshot)
            default:
                SmallChronoWidgetView(snapshot: entry.snapshot)
            }
        }
        .containerBackground(for: .widget) {
            switch family {
            case .systemSmall, .systemMedium, .systemLarge:
                ChronoColorScale.background
            default:
                Color.clear
            }
        }
    }
}

struct StepsWidget: Widget {
    let kind: String = "StepsChronoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StepsTimelineProvider()) { entry in
            StepsWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Steps Chronographe")
        .description("Suivez vos pas du jour, votre semaine complète, votre objectif Gold et vos séries.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
        .contentMarginsDisabled()
    }
}

@main
struct StepsWidgetBundle: WidgetBundle {
    var body: some Widget {
        StepsWidget()
    }
}

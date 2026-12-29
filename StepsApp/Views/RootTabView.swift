import Observation
import SwiftUI

public struct RootTabView: View {
    @Bindable var viewModel: StepsViewModel

    public init(viewModel: StepsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        TabView {
            TodayView(viewModel: viewModel)
                .chronoTabBarStyle()
                .tabItem {
                    Label("Aujourd'hui", systemImage: "figure.walk")
                }

            WeeklyStatsView(viewModel: viewModel)
                .chronoTabBarStyle()
                .tabItem {
                    Label("Semaine", systemImage: "chart.bar.xaxis")
                }

            StatisticsView(viewModel: viewModel)
                .chronoTabBarStyle()
                .tabItem {
                    Label("Statistiques", systemImage: "calendar")
                }

            NotificationsView(viewModel: viewModel)
                .chronoTabBarStyle()
                .tabItem {
                    Label("Rappels", systemImage: "bell")
                }

            SettingsView(viewModel: viewModel)
                .chronoTabBarStyle()
                .tabItem {
                    Label("Réglages", systemImage: "slider.horizontal.3")
                }
        }
        .tint(ChronoColorScale.goldAccent)
        .background(ChronoColorScale.background.ignoresSafeArea())
    }
}

private extension View {
    func chronoTabBarStyle() -> some View {
        self
            .toolbarBackground(ChronoColorScale.background, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .tabBar)
    }
}

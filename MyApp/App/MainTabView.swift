import SwiftUI

enum AppTab: Hashable {
    case home, social, stats, settings
}

struct MainTabView: View {
    @State private var selection: AppTab = .home

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "circle.circle", value: AppTab.home) {
                HomeView()
            }
            Tab("Social", systemImage: "person.2", value: AppTab.social) {
                SocialView()
            }
            Tab("Stats", systemImage: "chart.bar", value: AppTab.stats) {
                StatsView()
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

#Preview {
    MainTabView()
        .previewEnvironment()
}

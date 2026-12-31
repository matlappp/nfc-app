import SwiftUI

enum AppTab: String, Hashable {
    case home, schedules, feed, groups, stats

    /// Home, or in debug builds the tab named by `-ClaspTab <name>` at launch, for screenshots.
    /// `-ClaspDemo friends` opens Groups when no tab is named.
    static var initial: AppTab {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "ClaspTab"), let tab = AppTab(rawValue: name) {
            return tab
        }
        if DemoLaunch.current == .friends {
            return .groups
        }
        #endif
        return .home
    }
}

struct MainTabView: View {
    @State private var selection = AppTab.initial

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "circle.circle", value: AppTab.home) {
                HomeView()
            }
            Tab("Schedules", systemImage: "calendar", value: AppTab.schedules) {
                SchedulesView()
            }
            Tab("Feed", systemImage: "person.2", value: AppTab.feed) {
                FeedView()
            }
            Tab("Groups", systemImage: "person.3", value: AppTab.groups) {
                FriendsHubView()
            }
            Tab("Stats", systemImage: "chart.bar", value: AppTab.stats) {
                StatsView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

#Preview {
    MainTabView()
        .previewEnvironment()
}

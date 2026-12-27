import SwiftData
import SwiftUI

/// Locked time: an overview of the pace, and a breakdown by day, week, month and all time.
struct StatsView: View {
    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]
    @AppStorage(AppStorageKey.statsAge) private var age = AppDefaults.statsAge
    @AppStorage(AppStorageKey.statsTargetAge) private var targetAge = AppDefaults.statsTargetAge
    @Environment(\.colorScheme) private var colorScheme
    @State private var page: StatsPage
    @State private var scope: StatsScope = .week
    @State private var anchor = Date.now
    @State private var selected: FocusSession?
    @State private var compact = false

    init(page: StatsPage = .overview) {
        var page = page
        var scope = StatsScope.week
        #if DEBUG
        // `-ClaspStats breakdown` and `-ClaspScope day|week|month|all`, for screenshots.
        if UserDefaults.standard.string(forKey: "ClaspStats") == "breakdown" {
            page = .breakdown
        }
        if let name = UserDefaults.standard.string(forKey: "ClaspScope"), let stored = StatsScope(rawValue: name) {
            scope = stored
        }
        #endif
        _page = State(initialValue: page)
        _scope = State(initialValue: scope)
    }

    var body: some View {
        let ink = StatsPalette.resolve(colorScheme)
        NavigationStack {
            ScrollViewReader { proxy in
                TimelineView(.everyMinute) { context in
                    let model = StatsModel(sessions: sessions, now: context.date)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            StatsTabs(
                                selection: page,
                                options: [(StatsPage.overview, StatsPage.overview.title), (.breakdown, StatsPage.breakdown.title)],
                                compact: compact
                            ) { page = $0 }
                            .padding(.bottom, page == .overview ? 23 : 15)
                            .id("stats-top")
                            switch page {
                            case .overview:
                                StatsOverview(
                                    model: model,
                                    age: $age,
                                    targetAge: $targetAge,
                                    compact: compact,
                                    onExplore: { page = .breakdown }
                                )
                            case .breakdown:
                                StatsBreakdown(
                                    model: model,
                                    sessions: sessions,
                                    scope: $scope,
                                    anchor: $anchor,
                                    compact: compact
                                ) { selected = $0 }
                            }
                        }
                        .padding(.horizontal, compact ? 15 : 22)
                        .padding(.top, Spacing.m)
                        .padding(.bottom, Spacing.xxl * 2 + Spacing.l)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
                .onChange(of: page) { _, _ in
                    proxy.scrollTo("stats-top", anchor: .top)
                }
                .onChange(of: scope) { _, _ in
                    proxy.scrollTo("stats-top", anchor: .top)
                }
                .onChange(of: anchor) { _, _ in
                    proxy.scrollTo("stats-top", anchor: .top)
                }
            }
            .background(Color.surfaceBase.ignoresSafeArea())
            .navigationTitle("Stats")
            .sheet(item: $selected) { session in
                SessionReviewView(session: session, isJustFinished: false)
            }
        }
        .foregroundStyle(ink.foreground)
        .tint(ink.foreground)
        .environment(\.statsPalette, ink)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            compact = width > 0 && width <= 360
        }
        .onChange(of: age) { _, _ in clampAges() }
        .onChange(of: targetAge) { _, _ in clampAges() }
        .task { clampAges() }
    }

    /// Age stays between 1 and 119, and the projection always ends later.
    private func clampAges() {
        let nextAge = min(119, max(1, age))
        let nextTarget = min(120, max(nextAge + 1, targetAge))
        if age != nextAge { age = nextAge }
        if targetAge != nextTarget { targetAge = nextTarget }
    }
}

#Preview("Overview") {
    StatsView()
        .previewEnvironment()
}

#Preview("Breakdown") {
    StatsView(page: .breakdown)
        .previewEnvironment()
}

#Preview("Empty") {
    StatsView()
        .previewEnvironment(empty: true)
}

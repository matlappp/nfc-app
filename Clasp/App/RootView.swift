import SwiftUI

/// Shows onboarding until it's done, then the tabs. Owns haptics, the error alert when no sheet is up,
/// and the sheet to post a session that just ended.
struct RootView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppStorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @AppStorage(AppStorageKey.appearance) private var appearance: Appearance = .system

    var body: some View {
        @Bindable var clasp = clasp
        Group {
            if hasCompletedOnboarding {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .transition(.opacity)
        .animation(.smooth, value: hasCompletedOnboarding)
        .font(AppTextStyle.body.font)
        .preferredColorScheme(appearance.colorScheme)
        .claspFeedback(trigger: clasp.isLockedIn) { _, isLockedIn in
            isLockedIn ? .success : .impact(weight: .light)
        }
        .sheet(item: $clasp.sessionToReview) { session in
            SessionReviewView(session: session)
                .claspSheet()
        }
        .claspErrorAlert()
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { clasp.refresh() }
        }
    }
}

#Preview("Onboarding") {
    RootView()
        .previewEnvironment(empty: true)
}

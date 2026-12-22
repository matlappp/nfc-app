import SwiftUI

/// Shows onboarding until it's done, then the tabs. Owns app-wide alerts, haptics,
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
        .preferredColorScheme(appearance.colorScheme)
        .claspFeedback(trigger: clasp.isLockedIn) { _, isLockedIn in
            isLockedIn ? .success : .impact(weight: .light)
        }
        .sheet(item: $clasp.sessionToReview) { session in
            SessionReviewView(session: session)
        }
        .alert(isPresented: errorIsPresented, error: clasp.presentedError) { _ in
            Button("OK", role: .cancel) {}
        } message: { error in
            if let suggestion = error.recoverySuggestion {
                Text(suggestion)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { clasp.refresh() }
        }
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { clasp.presentedError != nil },
            set: { if !$0 { clasp.presentedError = nil } }
        )
    }
}

#Preview("Onboarding") {
    RootView()
        .previewEnvironment(empty: true)
}

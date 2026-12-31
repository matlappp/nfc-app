import StoreKit
import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @Query private var cards: [PairedCard]
    @Query private var modes: [BlockMode]
    @AppStorage(AppStorageKey.dailyGoalMinutes) private var goalMinutes = AppDefaults.dailyGoalMinutes
    @AppStorage(AppStorageKey.strictMode) private var strictMode = false
    @AppStorage(AppStorageKey.haptics) private var haptics = true
    @AppStorage(AppStorageKey.appearance) private var appearance: Appearance = .system
    @AppStorage(AppStorageKey.displayName) private var displayName = ""
    @State private var showsHowItWorks = false
    @State private var showsEraseConfirmation = false

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    #if DEBUG
                    practiceSection
                    #endif
                    profileSection
                    claspSection
                    blockingSection
                    ReminderSection()
                    preferencesSection
                    supportSection
                    eraseSection
                    aboutSection
                }
                .listRowBackground(Color.surfaceRaised)
            }
            .claspForm()
            .claspTitle(Text("Settings"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showsHowItWorks) {
                HowItWorksView()
                    .claspSheet()
            }
            .confirmationDialog("Erase all Clasp data?", isPresented: $showsEraseConfirmation, titleVisibility: .visible) {
                Button("Erase all data", role: .destructive) {
                    clasp.eraseAllData()
                }
            } message: {
                Text("This removes your sessions, posts, cards, modes, schedules and settings. It can't be undone.")
            }
            .onChange(of: strictMode) {
                // Apply right away to a session or schedule that's running.
                clasp.refresh()
            }
        }
    }

    // MARK: - Sections

    #if DEBUG
    @AppStorage(AppStorageKey.practiceCard) private var practiceCard = false

    private var practiceSection: some View {
        Section {
            Toggle("Try without a card", isOn: Binding(
                get: { practiceCard },
                set: { enabled in
                    guard clasp.setPracticeCard(enabled) else { return }
                    practiceCard = enabled
                }
            ))
            .disabled(clasp.isLockedIn && practiceCard)
        } header: {
            Text("Practice")
        } footer: {
            if clasp.isLockedIn && practiceCard {
                Text("Unlock before turning this off. Scans stand in for your card until then.")
            } else {
                Text("Scans, groups and lock-ins work without a Clasp card. Apps lock only when Screen Time is on and the mode has apps. Turn this off when your card arrives.")
            }
        }
    }
    #endif

    private var profileSection: some View {
        Section {
            TextField("Your name", text: $displayName)
                .textContentType(.name)
                .submitLabel(.done)
        } header: {
            Text("Profile")
        } footer: {
            Text("Friends see this on your posts and the leaderboard.")
        }
    }

    private var claspSection: some View {
        Section {
            NavigationLink {
                CardsView()
            } label: {
                LabeledContent("Cards") {
                    Text(cards.count, format: .number)
                }
            }
            NavigationLink {
                ModesView()
            } label: {
                LabeledContent("Modes") {
                    Text(modes.count, format: .number)
                }
            }
            Picker("Daily goal", selection: $goalMinutes) {
                ForEach(AppDefaults.goalOptions, id: \.self) { minutes in
                    Text(DurationFormat.short(TimeInterval(minutes * 60))).tag(minutes)
                }
            }
        }
    }

    private var blockingSection: some View {
        Section {
            LabeledContent("Screen Time access") {
                if clasp.screenTime.isAuthorized {
                    Text("On")
                } else {
                    Button("Turn On") {
                        Task { await clasp.requestScreenTimeAccess() }
                    }
                }
            }
            Toggle("Strict mode", isOn: $strictMode)
                .disabled(clasp.isLockedIn && strictMode)
            LabeledContent("Emergency unlocks") {
                Text("\(clasp.emergencyReleasesLeft) of \(AppConfig.emergencyReleasesPerMonth) left")
            }
        } header: {
            Text("Blocking")
        } footer: {
            Text("Strict mode stops apps from being deleted while you're locked in, Clasp included. Emergency unlocks work without your card and refill on the 1st of each month.")
        }
    }

    private var preferencesSection: some View {
        Section("Preferences") {
            Picker("Appearance", selection: $appearance) {
                ForEach(Appearance.allCases) { appearance in
                    Text(appearance.title).tag(appearance)
                }
            }
            Toggle("Haptics", isOn: $haptics)
        }
    }

    private var supportSection: some View {
        Section("Support") {
            Button("How Clasp works") {
                showsHowItWorks = true
            }
            Link("Get a Clasp card", destination: AppConfig.shopURL)
            Link("Contact support", destination: AppConfig.supportURL)
            Button("Rate Clasp") {
                requestReview()
            }
            // A text label, like the other rows.
            ShareLink(item: AppConfig.shareURL) {
                Text("Share Clasp")
            }
        }
    }

    private var eraseSection: some View {
        Section {
            Button("Erase all data", role: .destructive) {
                showsEraseConfirmation = true
            }
            .disabled(clasp.isLockedIn)
        } footer: {
            if clasp.isLockedIn {
                Text("Unlock before erasing data.")
            }
        }
    }

    private var aboutSection: some View {
        Section {
            Link("Privacy Policy", destination: AppConfig.privacyPolicyURL)
            Link("Terms of Use", destination: AppConfig.termsURL)
        } header: {
            Text("About")
        } footer: {
            Text("Clasp \(AppConfig.version)")
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.l)
        }
    }
}

#Preview {
    SettingsView()
        .previewEnvironment()
}

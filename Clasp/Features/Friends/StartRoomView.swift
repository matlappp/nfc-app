import SwiftData
import SwiftUI

/// What you're working on, then a card scan opens your room. It stays open until you unlock.
struct StartRoomView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    #if DEBUG
    @AppStorage(AppStorageKey.practiceCard) private var practiceCard = false
    #endif
    /// Called just before the sheet closes. The scan starts after it has.
    var onStart: (BlockMode, LockInContext) -> Void

    @State private var title = ""
    @State private var category: SessionCategory? = .study

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionHeader("What are you working on?")
                        TextField("Orgo midterm review", text: $title)
                            .appText(.headline)
                            .submitLabel(.done)
                            .padding(Spacing.m)
                            .cardSurface(cornerRadius: Radius.button)
                            .accessibilityIdentifier("room.title")
                    }
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionHeader("Category")
                        CategoryGrid(selection: $category)
                    }
                    if let current = modes.current(selectedID: selectedModeID) {
                        SectionHeader("Locks") {
                            Picker("Mode", selection: Binding(get: { current.id }, set: { selectedModeID = $0.uuidString })) {
                                ForEach(modes) { mode in
                                    Label(mode.name, systemImage: mode.symbol).tag(mode.id)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                    }
                    Text("Your room stays open until you unlock. Friends can join once Clasp has accounts.")
                        .appText(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                .padding(Spacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button {
                    start()
                } label: {
                    #if DEBUG
                    if practiceCard {
                        Label("Start room", systemImage: "wave.3.right")
                    } else {
                        Label("Scan to start", systemImage: "wave.3.right")
                    }
                    #else
                    Label("Scan to start", systemImage: "wave.3.right")
                    #endif
                }
                .buttonStyle(.claspPrimary)
                .disabled(modes.isEmpty)
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.s)
                .background(Color.surfaceBase)
                .accessibilityIdentifier("room.start")
            }
            .claspPage()
            .claspTitle(Text("Start a room"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func start() {
        guard let mode = modes.current(selectedID: selectedModeID) else { return }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        onStart(mode, LockInContext(title: name.isEmpty ? nil : name, category: category, isRoom: true))
        dismiss()
    }
}

#Preview {
    StartRoomView { _, _ in }
        .previewEnvironment()
}

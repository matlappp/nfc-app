import SwiftData
import SwiftUI

/// What you're working on, then a card scan locks you in with the group. It stays open until you unlock.
struct GroupLockInView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @AppStorage(AppStorageKey.selectedModeID) private var selectedModeID = ""
    #if DEBUG
    @AppStorage(AppStorageKey.practiceCard) private var practiceCard = false
    #endif
    let group: FriendGroup
    /// Called just before the sheet closes. The scan starts after it has.
    var onStart: (BlockMode, LockInContext) -> Void

    @State private var title = ""
    @State private var category: SessionCategory?

    init(group: FriendGroup, onStart: @escaping (BlockMode, LockInContext) -> Void) {
        self.group = group
        self.onStart = onStart
        _category = State(initialValue: group.live?.category ?? .study)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionHeader("Group")
                        Text(group.name)
                            .appText(.headline)
                        Text("With \(group.memberList)")
                            .appText(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionHeader("What are you working on?")
                        TextField(group.name, text: $title)
                            .appText(.headline)
                            .submitLabel(.done)
                            .padding(Spacing.m)
                            .cardSurface(cornerRadius: Radius.button)
                            .accessibilityIdentifier("group.title")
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
                    Text("You lock in with \(group.name). The group stays up until you unlock. Friends can join once Clasp has accounts.")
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
                        Label("Lock in", systemImage: "wave.3.right")
                    } else {
                        Label("Scan to lock in", systemImage: "wave.3.right")
                    }
                    #else
                    Label("Scan to lock in", systemImage: "wave.3.right")
                    #endif
                }
                .buttonStyle(.claspPrimary)
                .disabled(modes.isEmpty)
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.s)
                .background(Color.surfaceBase)
                .accessibilityIdentifier("group.lockIn")
            }
            .claspPage()
            .claspTitle(Text("Lock in"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func start() {
        guard let mode = modes.current(selectedID: selectedModeID) else { return }
        let typed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        onStart(mode, LockInContext(
            title: typed.isEmpty ? group.name : typed,
            category: category,
            groupID: group.id,
            groupName: group.name
        ))
        dismiss()
    }
}

#Preview {
    GroupLockInView(group: FriendGroup(
        id: UUID(), name: "Orgo crew",
        memberIDs: [], memberNames: ["Maya Chen", "Noah Singh"],
        live: nil, isLocal: true
    )) { _, _ in }
        .previewEnvironment()
}

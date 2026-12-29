import SwiftData
import SwiftUI

/// Every mode, each with its own set of apps to shield.
struct ModesView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.modelContext) private var context
    @Query(sort: \BlockMode.createdAt) private var modes: [BlockMode]
    @State private var newMode: BlockMode?

    var body: some View {
        List {
            Section {
                ForEach(modes) { mode in
                    NavigationLink {
                        ModeEditorView(mode: mode)
                    } label: {
                        ModeRow(mode: mode)
                    }
                    .deleteDisabled(!canDelete(mode))
                }
                .onDelete(perform: delete)
            } footer: {
                Text("A mode is a set of apps to lock. Make one for work and one for bedtime, then pick it on Home.")
            }
            .listRowBackground(Color.surfaceRaised)
        }
        .claspForm()
        .claspTitle(Text("Modes"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New mode", systemImage: "plus") {
                    let mode = BlockMode(name: String(localized: "New mode"))
                    context.insert(mode)
                    newMode = mode
                }
            }
        }
        .sheet(item: $newMode) { mode in
            NavigationStack {
                ModeEditorView(mode: mode, showsDoneButton: true)
            }
            .claspSheet()
        }
    }

    /// Keep at least one mode, and never delete the one that's shielding right now.
    private func canDelete(_ mode: BlockMode) -> Bool {
        modes.count > 1 && clasp.activeSession?.modeID != mode.id
    }

    private func delete(at offsets: IndexSet) {
        for mode in offsets.map({ modes[$0] }) where canDelete(mode) {
            context.delete(mode)
        }
    }
}

private struct ModeRow: View {
    let mode: BlockMode

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(mode.name)
                Text(mode.selection.summary)
                    .appText(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        } icon: {
            Image(systemName: mode.symbol)
        }
    }
}

#Preview {
    NavigationStack {
        ModesView()
    }
    .previewEnvironment()
}

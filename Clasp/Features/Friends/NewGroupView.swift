import SwiftData
import SwiftUI

/// A name and the friends who belong in a group. Locking in happens from the group afterwards.
struct NewGroupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let friends: [Friend]

    @State private var name = ""
    @State private var chosen: Set<Friend.ID> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        SectionHeader("Name")
                        TextField("Orgo crew", text: $name)
                            .appText(.headline)
                            .submitLabel(.done)
                            .padding(Spacing.m)
                            .cardSurface(cornerRadius: Radius.button)
                            .accessibilityIdentifier("group.name")
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        SectionHeader("With", caption: "At least one")
                        if orderedFriends.isEmpty {
                            Text("Add a friend before you make a group.")
                                .appText(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }
                        ForEach(orderedFriends) { friend in
                            friendRow(friend)
                        }
                    }
                }
                .padding(Spacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button("Create group") {
                    create()
                }
                .buttonStyle(.claspPrimary)
                .disabled(chosen.isEmpty)
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.s)
                .background(Color.surfaceBase)
                .accessibilityIdentifier("group.create")
            }
            .claspPage()
            .claspTitle(Text("New group"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var orderedFriends: [Friend] {
        friends.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The typed name, or the friends' names when the field is left blank.
    private var resolvedName: String {
        if !trimmedName.isEmpty { return trimmedName }
        let names = orderedFriends.filter { chosen.contains($0.id) }.map(\.firstName)
        let list = names.formatted(.list(type: .and, width: .short))
        return list.isEmpty ? String(localized: "Focus group") : list
    }

    private func friendRow(_ friend: Friend) -> some View {
        let isChosen = chosen.contains(friend.id)
        return Button {
            if isChosen {
                chosen.remove(friend.id)
            } else {
                chosen.insert(friend.id)
            }
        } label: {
            HStack(spacing: 12) {
                Avatar(name: friend.name, size: 34)
                Text(friend.name)
                    .appText(.callout)
                Spacer()
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChosen ? Color.actionPrimary : Color.textTertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func create() {
        let picked = orderedFriends.filter { chosen.contains($0.id) }
        guard !picked.isEmpty else { return }
        context.insert(FocusGroup(
            name: resolvedName,
            memberIDs: picked.map(\.id.uuidString),
            memberNames: picked.map(\.name)
        ))
        try? context.save()
        dismiss()
    }
}

#Preview {
    NewGroupView(friends: [])
        .previewEnvironment()
}

import SwiftData
import SwiftUI

/// Paired cards: add, rename, remove.
struct CardsView: View {
    @Environment(ClaspController.self) private var clasp
    @Query(sort: \PairedCard.pairedAt) private var cards: [PairedCard]
    @State private var renaming: PairedCard?
    @State private var draftName = ""

    var body: some View {
        List {
            Group {
            Section {
                HStack(spacing: Spacing.s) {
                    cardPhoto("ClaspCardFront")
                    cardPhoto("ClaspCardBack")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Clasp card")
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                if cards.isEmpty {
                    Text("No cards paired yet.")
                        .foregroundStyle(Color.textSecondary)
                }
                ForEach(cards) { card in
                    CardRow(card: card)
                        .contextMenu {
                            Button("Rename", systemImage: "pencil") {
                                draftName = card.name
                                renaming = card
                            }
                        }
                        .swipeActions {
                            if clasp.canRemove(card) {
                                Button("Remove", role: .destructive) {
                                    clasp.remove(card)
                                }
                            }
                        }
                }
            } footer: {
                Text("Keep your card somewhere you'd have to get up for, like by the front door. While you're locked in, your last card can't be removed.")
            }

            Section {
                Button {
                    Task { await clasp.pairCard() }
                } label: {
                    Label("Pair a card", systemImage: "plus")
                }
                .disabled(clasp.isScanning)
                Link(destination: AppConfig.shopURL) {
                    Label("Get a Clasp card", systemImage: "bag")
                }
            }
            }
            .listRowBackground(Color.surfaceRaised)
        }
        .claspForm()
        .claspTitle(Text("Cards"))
        .alert("Rename card", isPresented: isRenaming) {
            TextField("Name", text: $draftName)
            Button("Save") {
                let name = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { renaming?.name = name }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func cardPhoto(_ name: String) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    private var isRenaming: Binding<Bool> {
        Binding(
            get: { renaming != nil },
            set: { if !$0 { renaming = nil } }
        )
    }
}

private struct CardRow: View {
    let card: PairedCard

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(card.name)
            Text("Paired \(card.pairedAt, format: .dateTime.month().day().year())")
                .appText(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.vertical, Spacing.xxs)
    }
}

#Preview {
    NavigationStack {
        CardsView()
    }
    .previewEnvironment()
}

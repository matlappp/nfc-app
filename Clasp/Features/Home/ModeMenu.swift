import SwiftUI

/// The mode picker under the ring.
struct ModeMenu: View {
    let modes: [BlockMode]
    let current: BlockMode
    var onSelect: (BlockMode) -> Void
    var onEdit: (BlockMode) -> Void
    var onNew: () -> Void

    var body: some View {
        Menu {
            Picker("Mode", selection: selection) {
                ForEach(modes) { mode in
                    Label(mode.name, systemImage: mode.symbol)
                        .tag(mode.id)
                }
            }
            Divider()
            Button("Edit \(current.name)", systemImage: "slider.horizontal.3") {
                onEdit(current)
            }
            Button("New mode", systemImage: "plus") {
                onNew()
            }
        } label: {
            HStack(spacing: Spacing.s) {
                Image(systemName: current.symbol)
                Text(current.name)
                Text(current.selection.summary)
                    .foregroundStyle(Color.textSecondary)
                Image(systemName: "chevron.up.chevron.down")
                    .imageScale(.small)
                    .foregroundStyle(Color.textSecondary)
            }
            .appText(.callout)
            .lineLimit(1)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 44)
            .cardSurface(cornerRadius: Radius.button)
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.modeMenu")
    }

    private var selection: Binding<UUID> {
        Binding(
            get: { current.id },
            set: { id in
                if let mode = modes.first(where: { $0.id == id }) { onSelect(mode) }
            }
        )
    }
}

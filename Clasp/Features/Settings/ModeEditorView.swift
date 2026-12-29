import FamilyControls
import SwiftData
import SwiftUI

/// Name, symbol and shielded apps for one mode. Locked while that mode is clasped.
struct ModeEditorView: View {
    @Environment(ClaspController.self) private var clasp
    @Environment(\.dismiss) private var dismiss
    @Bindable var mode: BlockMode
    var showsDoneButton = false
    @State private var showsPicker = false

    var body: some View {
        let selection = mode.selection
        Form {
            Group {
            Section {
                TextField("Name", text: $mode.name)
            }
            Section("Symbol") {
                SymbolGrid(selection: $mode.symbol)
            }
            Section {
                Button(selection.isEmpty ? "Choose apps" : "Change apps") {
                    showsPicker = true
                }
                ForEach(Array(selection.applicationTokens), id: \.self) { token in
                    Label(token)
                }
                ForEach(Array(selection.categoryTokens), id: \.self) { token in
                    Label(token)
                }
                ForEach(Array(selection.webDomainTokens), id: \.self) { token in
                    Label(token)
                }
            } header: {
                Text("Locks")
            } footer: {
                if isLocked {
                    Text("Unlock to change this mode.")
                } else {
                    Text(selection.summary)
                }
            }
            }
            .listRowBackground(Color.surfaceRaised)
        }
        .disabled(isLocked)
        .claspForm()
        .claspTitle(Text(verbatim: mode.name.isEmpty ? String(localized: "Mode") : mode.name))
        .familyActivityPicker(isPresented: $showsPicker, selection: $mode.selection)
        .toolbar {
            if showsDoneButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onDisappear {
            if mode.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                mode.name = String(localized: "Mode")
            }
        }
    }

    /// Changing the apps of the mode that's shielding now would be a way around Clasp.
    private var isLocked: Bool {
        clasp.activeSession?.modeID == mode.id
    }
}

private struct SymbolGrid: View {
    @Binding var selection: String
    @ScaledMetric private var size: CGFloat = 48

    private let names: [String: LocalizedStringKey] = [
        "circle": "Circle", "moon": "Moon", "sun.max": "Sun", "briefcase": "Work",
        "book": "Reading", "figure.walk": "Walk", "fork.knife": "Meals", "bed.double": "Sleep",
    ]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: Spacing.m) {
            ForEach(BlockMode.symbols, id: \.self) { symbol in
                let isSelected = selection == symbol
                Button {
                    selection = symbol
                } label: {
                    Image(systemName: symbol)
                        .font(.title3)
                        .frame(width: size, height: size)
                        .foregroundStyle(isSelected ? Color.actionOnPrimary : Color.textPrimary)
                        .background(isSelected ? Color.actionPrimary : Color.fillSubtle, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(names[symbol] ?? "Symbol"))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, Spacing.s)
        .claspFeedback(.selection, trigger: selection)
    }
}

#Preview {
    NavigationStack {
        ModeEditorView(mode: BlockMode(name: "Focus"))
    }
    .previewEnvironment()
}

import SwiftData
import SwiftUI

extension View {
    /// The screen's title, set in Clasp's face. `large` is for the root of a tab or a pushed page.
    func claspTitle(_ title: Text, large: Bool = false) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(large ? .large : .inline)
            .toolbar {
                if large {
                    ToolbarItem(placement: .largeTitle) {
                        title
                            .appText(.display)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                ToolbarItem(placement: .title) {
                    title.appText(.headline)
                }
            }
    }

    /// The page color behind a scrolling screen.
    func claspPage() -> some View {
        background(Color.surfaceBase.ignoresSafeArea())
    }

    /// A form or list on the page color. Give its sections `.listRowBackground(Color.surfaceRaised)`.
    func claspForm() -> some View {
        scrollContentBackground(.hidden)
            .claspPage()
    }

    /// A sheet on the page color, which shows errors over itself instead of being closed by them.
    func claspSheet() -> some View {
        presentationBackground(Color.surfaceBase)
            .claspErrorAlert()
    }

    /// Presents the controller's errors, when this is the screen on top.
    func claspErrorAlert() -> some View {
        modifier(ClaspErrorAlert())
    }
}

/// An alert presented from under a sheet closes the sheet, so the root and each sheet have their own,
/// and only the last one to appear presents.
private struct ClaspErrorAlert: ViewModifier {
    @Environment(ClaspController.self) private var clasp
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { clasp.alertHosts.append(id) }
            .onDisappear { clasp.alertHosts.removeAll { $0 == id } }
            .alert(isPresented: isPresented, error: clasp.presentedError) { _ in
                Button("OK", role: .cancel) {}
            } message: { error in
                if let suggestion = error.recoverySuggestion {
                    Text(suggestion)
                }
            }
    }

    private var isPresented: Binding<Bool> {
        Binding(
            get: { clasp.presentedError != nil && clasp.alertHosts.last == id },
            set: { if !$0 { clasp.presentedError = nil } }
        )
    }
}

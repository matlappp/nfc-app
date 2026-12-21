import SwiftUI

extension View {
    /// Plays haptic feedback when `trigger` changes, unless haptics are off in Settings.
    func claspFeedback<T: Equatable>(trigger: T, _ feedback: @escaping (T, T) -> SensoryFeedback?) -> some View {
        modifier(ClaspFeedbackModifier(trigger: trigger, feedback: feedback))
    }

    func claspFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View {
        claspFeedback(trigger: trigger) { _, _ in feedback }
    }
}

private struct ClaspFeedbackModifier<T: Equatable>: ViewModifier {
    @AppStorage(AppStorageKey.haptics) private var isEnabled = true
    let trigger: T
    let feedback: (T, T) -> SensoryFeedback?

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: trigger) { old, new in
            isEnabled ? feedback(old, new) : nil
        }
    }
}

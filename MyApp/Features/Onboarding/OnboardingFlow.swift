import FamilyControls
import Observation

/// Where the person is in onboarding, and what they picked along the way.
@Observable
final class OnboardingFlow {
    enum Step: Int, CaseIterable {
        case welcome, goal, screenTime, apps, card, reminders, ready
    }

    private(set) var step: Step = .welcome
    /// Direction of the last move, for the page transition.
    private(set) var isMovingForward = true
    var goalMinutes = AppDefaults.dailyGoalMinutes
    var selection = FamilyActivitySelection()

    var progress: Double {
        Double(step.rawValue) / Double(Step.allCases.count - 1)
    }

    var canGoBack: Bool { step != .welcome }

    func next() {
        go(to: Step(rawValue: step.rawValue + 1))
    }

    func back() {
        go(to: Step(rawValue: step.rawValue - 1))
    }

    func go(to target: Step?) {
        guard let target, target != step else { return }
        isMovingForward = target.rawValue > step.rawValue
        step = target
    }
}

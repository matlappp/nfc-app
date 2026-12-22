import DeviceActivity
import Foundation

/// Locks and unlocks scheduled apps while Clasp isn't running. iOS wakes it at the start and end of each
/// interval Clasp asked it to watch (see `ScheduleActivity`).
///
/// It decides from the schedule's real times, not from which interval woke it, so it copes with
/// overnight schedules split at midnight and with callbacks that arrive a little early or late.
/// The class name must match NSExtensionPrincipalClass in Info.plist.
class ScheduleMonitor: DeviceActivityMonitor {
    /// iOS can wake the extension a moment before an interval starts.
    private let startTolerance: TimeInterval = 60
    /// Looking past the end tells the midnight split of an overnight schedule from its real end.
    private let endLookahead: TimeInterval = 120

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard let id = ScheduleActivity.scheduleID(from: activity),
              let snapshot = ScheduleStorage.loadSnapshot(),
              let rule = snapshot.rules.first(where: { $0.id == id })
        else { return }

        let now = Date()
        guard rule.shouldLock(at: now.addingTimeInterval(startTolerance)) else { return }
        Shields.lock(rule, preventAppRemoval: snapshot.preventAppRemoval)
        ScheduleStorage.append(ScheduleEvent(
            kind: .started,
            scheduleID: id,
            date: now,
            name: rule.name,
            categoryRawValue: rule.categoryRawValue
        ))
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard let id = ScheduleActivity.scheduleID(from: activity) else { return }

        let now = Date()
        let rule = ScheduleStorage.loadSnapshot()?.rules.first { $0.id == id }
        if let rule, rule.window.isActive(at: now.addingTimeInterval(endLookahead), calendar: .current) {
            // The first half of an overnight schedule ends at midnight. The lock carries on.
            return
        }
        Shields.unlockSchedule(id)
        ScheduleStorage.append(ScheduleEvent(kind: .ended, scheduleID: id, date: now))
    }
}

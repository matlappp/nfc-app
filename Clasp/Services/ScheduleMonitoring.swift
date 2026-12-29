import DeviceActivity
import Foundation

/// Tells iOS when each schedule runs, so it wakes the ClaspSchedule extension at every start and end.
enum ScheduleMonitoring {
    /// Shares `snapshot` with the extension, then starts watching new or changed schedules and stops the rest.
    /// - Throws: `DeviceActivityCenter.MonitoringError` for the first schedule iOS refused.
    static func update(_ snapshot: ScheduleSnapshot) throws {
        ScheduleStorage.save(snapshot)

        var wanted: [DeviceActivityName: DeviceActivitySchedule] = [:]
        for rule in snapshot.rules {
            wanted.merge(ScheduleActivity.intervals(for: rule)) { current, _ in current }
        }

        let center = DeviceActivityCenter()
        let stale = center.activities.filter { ScheduleActivity.isSchedule($0) && wanted[$0] == nil }
        if !stale.isEmpty {
            center.stopMonitoring(stale)
        }

        var firstError: (any Error)?
        for (name, schedule) in wanted where center.schedule(for: name) != schedule {
            do {
                try center.startMonitoring(name, during: schedule)
            } catch {
                firstError = firstError ?? error
            }
        }
        if let firstError {
            throw firstError
        }
    }

    static func stopAll() {
        let center = DeviceActivityCenter()
        center.stopMonitoring(center.activities.filter(ScheduleActivity.isSchedule))
    }
}

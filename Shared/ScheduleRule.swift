import DeviceActivity
import Foundation

/// A schedule as the ClaspSchedule extension sees it. Clasp writes them to the App Group whenever schedules change.
nonisolated struct ScheduleRule: Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var categoryRawValue: String?
    var window: ScheduleWindow
    /// The encoded `FamilyActivitySelection` to shield.
    var selectionData: Data
    /// Set when someone unlocks early with their card. The schedule stays unlocked until then.
    var skippedUntil: Date?

    /// True when the schedule should be locking apps at `date`.
    func shouldLock(at date: Date, calendar: Calendar = .current) -> Bool {
        guard window.isActive(at: date, calendar: calendar) else { return false }
        if let skippedUntil, date < skippedUntil { return false }
        return true
    }
}

/// Everything the extension needs, saved as one file.
nonisolated struct ScheduleSnapshot: Codable, Sendable {
    var rules: [ScheduleRule] = []
    /// Strict mode: also stop apps from being deleted while a schedule locks.
    var preventAppRemoval = false
}

/// A schedule starting or ending, logged by the extension so Clasp can count the time in Stats.
nonisolated struct ScheduleEvent: Codable, Sendable {
    enum Kind: String, Codable, Sendable {
        case started, ended
    }

    var kind: Kind
    var scheduleID: UUID
    var date: Date
    /// The schedule's name and category when it started, so a deleted schedule's time still reads right.
    var name: String?
    var categoryRawValue: String?
}

/// Files in the App Group: the current schedules, and a log of starts and ends.
nonisolated enum ScheduleStorage {
    private static var folder: URL? {
        AppGroup.containerURL?.appending(path: "Schedules", directoryHint: .isDirectory)
    }

    private static var snapshotURL: URL? {
        folder?.appending(path: "schedules.json", directoryHint: .notDirectory)
    }

    private static var eventsFolder: URL? {
        folder?.appending(path: "Events", directoryHint: .isDirectory)
    }

    static func loadSnapshot() -> ScheduleSnapshot? {
        guard let snapshotURL, let data = try? Data(contentsOf: snapshotURL) else { return nil }
        return try? JSONDecoder().decode(ScheduleSnapshot.self, from: data)
    }

    /// Returns false when there's no App Group to write to.
    @discardableResult
    static func save(_ snapshot: ScheduleSnapshot) -> Bool {
        guard let folder, let snapshotURL else { return false }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(snapshot).write(to: snapshotURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Logs an event in its own file, so the app and the extension never write the same file.
    static func append(_ event: ScheduleEvent) {
        guard let eventsFolder else { return }
        let milliseconds = Int(event.date.timeIntervalSince1970 * 1000)
        let file = eventsFolder.appending(path: "\(milliseconds)-\(UUID().uuidString).json", directoryHint: .notDirectory)
        do {
            try FileManager.default.createDirectory(at: eventsFolder, withIntermediateDirectories: true)
            try JSONEncoder().encode(event).write(to: file, options: .atomic)
        } catch {
            // Losing an event only costs Stats a few minutes. Shields don't depend on the log.
        }
    }

    /// Every logged event, oldest first. Removes them from the log.
    static func takeEvents() -> [ScheduleEvent] {
        let manager = FileManager.default
        guard let eventsFolder,
              let files = try? manager.contentsOfDirectory(at: eventsFolder, includingPropertiesForKeys: [.contentModificationDateKey])
        else { return [] }

        var events: [ScheduleEvent] = []
        for file in files where file.pathExtension == "json" {
            if let data = try? Data(contentsOf: file), let event = try? JSONDecoder().decode(ScheduleEvent.self, from: data) {
                events.append(event)
                try? manager.removeItem(at: file)
            } else if let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                      modified < Date().addingTimeInterval(-3600) {
                // Unreadable for an hour, so it isn't a file still being written.
                try? manager.removeItem(at: file)
            }
        }
        return events.sorted { $0.date < $1.date }
    }

    static func removeAll() {
        guard let folder else { return }
        try? FileManager.default.removeItem(at: folder)
    }
}

/// Names and times of the intervals Clasp asks iOS to watch for each schedule.
nonisolated enum ScheduleActivity {
    private static let prefix = "schedule."

    /// One daily interval, or two for an overnight schedule, split at midnight.
    /// iOS rejects intervals under 15 minutes, so a shorter half is stretched. The extension
    /// checks the schedule's real times, so stretching only shifts when iOS wakes it: in that
    /// rare case the lock starts or ends a few minutes late.
    static func intervals(for rule: ScheduleRule) -> [DeviceActivityName: DeviceActivitySchedule] {
        let window = rule.window
        let lastMinute = ScheduleWindow.minutesPerDay - 1
        let minimum = ScheduleWindow.minimumMinutes

        func name(_ part: String) -> DeviceActivityName {
            DeviceActivityName("\(prefix)\(rule.id.uuidString).\(part)")
        }
        func daily(from start: Int, to end: Int) -> DeviceActivitySchedule {
            DeviceActivitySchedule(
                intervalStart: DateComponents(hour: start / 60, minute: start % 60),
                intervalEnd: DateComponents(hour: end / 60, minute: end % 60),
                repeats: true
            )
        }

        guard window.isOvernight else {
            return [name("day"): daily(from: window.startMinute, to: window.endMinute)]
        }
        var intervals = [name("evening"): daily(from: min(window.startMinute, lastMinute - minimum), to: lastMinute)]
        if window.endMinute > 0 {
            intervals[name("morning")] = daily(from: 0, to: max(window.endMinute, minimum))
        }
        return intervals
    }

    static func isSchedule(_ activity: DeviceActivityName) -> Bool {
        activity.rawValue.hasPrefix(prefix)
    }

    static func scheduleID(from activity: DeviceActivityName) -> UUID? {
        guard isSchedule(activity),
              let id = activity.rawValue.dropFirst(prefix.count).split(separator: ".").first
        else { return nil }
        return UUID(uuidString: String(id))
    }
}

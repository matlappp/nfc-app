import SwiftUI
import UIKit

/// The daily "time to clasp" reminder: on or off, and when.
struct ReminderSection: View {
    @Environment(\.openURL) private var openURL
    @AppStorage(AppStorageKey.reminderEnabled) private var isEnabled = false
    @AppStorage(AppStorageKey.reminderMinutes) private var minutes = AppDefaults.reminderMinutes
    @State private var showsNotificationsOff = false

    var body: some View {
        Section {
            Toggle("Daily reminder", isOn: enabled)
            if isEnabled {
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("A nudge to clasp your phone at the same time each day.")
        }
        .onChange(of: minutes) {
            guard isEnabled else { return }
            Task { await ReminderService.schedule(atMinute: minutes) }
        }
        .alert("Notifications are off", isPresented: $showsNotificationsOff) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("To get reminders, allow notifications for Clasp in Settings.")
        }
    }

    private var enabled: Binding<Bool> {
        Binding(
            get: { isEnabled },
            set: { newValue in Task { await setEnabled(newValue) } }
        )
    }

    private var time: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes = (parts.hour ?? 21) * 60 + (parts.minute ?? 0)
            }
        )
    }

    private func setEnabled(_ newValue: Bool) async {
        guard newValue else {
            isEnabled = false
            ReminderService.cancel()
            return
        }
        if await ReminderService.requestPermission() {
            isEnabled = true
            await ReminderService.schedule(atMinute: minutes)
        } else {
            showsNotificationsOff = true
        }
    }
}

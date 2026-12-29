import SwiftUI

struct SettingsView: View {
    @AppStorage("sipSmallML") private var smallML: Double = 30.0
    @AppStorage("sipMediumML") private var mediumML: Double = 60.0
    @AppStorage("sipLargeML") private var largeML: Double = 120.0
    @AppStorage("hydrationReminderEnabled") private var reminderEnabled: Bool = false
    @AppStorage("hydrationReminderIntervalMin") private var reminderIntervalMin: Int = 60

    @State private var reminderStatus: String?
    @State private var isCheckingBackend = false
    @State private var backendHealthy: Bool?
    @State private var backendMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Sip Volumes (mL)") {
                    Stepper("Small: \(Int(smallML))", value: $smallML, in: 10...150, step: 5)
                    Stepper("Medium: \(Int(mediumML))", value: $mediumML, in: 20...300, step: 10)
                    Stepper("Large: \(Int(largeML))", value: $largeML, in: 50...500, step: 10)
                }

                Section("Hydration Reminders") {
                    Toggle("Remind Me", isOn: $reminderEnabled)
                        .onChange(of: reminderEnabled) { _, newValue in
                            applyReminder(enabled: newValue, interval: reminderIntervalMin)
                        }

                    if reminderEnabled {
                        Stepper(
                            "Every \(reminderIntervalMin)m",
                            value: $reminderIntervalMin,
                            in: 15...240,
                            step: 15
                        )
                        .onChange(of: reminderIntervalMin) { _, newInterval in
                            applyReminder(enabled: reminderEnabled, interval: newInterval)
                        }
                    }

                    if let reminderStatus {
                        Text(reminderStatus)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Backend") {
                    Button {
                        checkBackend()
                    } label: {
                        HStack {
                            if let healthy = backendHealthy {
                                Circle()
                                    .fill(healthy ? Color.green : Color.red)
                                    .frame(width: 8, height: 8)
                            }
                            Text(isCheckingBackend ? "Checking..." : "Check Backend")
                        }
                    }
                    .disabled(isCheckingBackend)

                    if let backendMessage {
                        Text(backendMessage)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }

    private func checkBackend() {
        isCheckingBackend = true
        backendMessage = nil
        Task {
            do {
                let health = try await BackendClient.shared.checkHealth()
                backendHealthy = (health.status == "ok")
                backendMessage = "DB: \(health.db ?? "unknown")"
                HapticService.success()
            } catch {
                backendHealthy = false
                backendMessage = error.localizedDescription
                HapticService.failure()
            }
            isCheckingBackend = false
        }
    }

    private func applyReminder(enabled: Bool, interval: Int) {
        Task {
            let ok = await NotificationService.shared.updateHydrationReminder(
                enabled: enabled,
                intervalMinutes: interval
            )
            if enabled && !ok {
                reminderEnabled = false
                reminderStatus = "Notification permission denied"
            } else {
                reminderStatus = enabled ? "Scheduled every \(interval)m" : nil
            }
        }
    }
}

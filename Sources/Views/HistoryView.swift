import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WaterLog.timestamp, order: .reverse) private var waterLogs: [WaterLog]
    @Query(sort: \SleepSession.startTime, order: .reverse) private var sleepSessions: [SleepSession]
    @Query(sort: \QuickActionLog.timestamp, order: .reverse) private var actionLogs: [QuickActionLog]
    @Query(sort: \MedicationLog.timestamp, order: .reverse) private var medicationLogs: [MedicationLog]
    @Query(sort: \FoodEntry.eatenAt, order: .reverse) private var foodEntries: [FoodEntry]

    @State private var isSyncing = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        syncNow()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.triangle.2.circlepath")
                            Text(isSyncing ? "Syncing..." : "Sync Now")
                        }
                    }
                    .disabled(isSyncing)
                }

                Section("Recent Water") {
                    if waterLogs.isEmpty {
                        Text("No water logged yet")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(waterLogs.prefix(5)) { log in
                            HStack {
                                Text("\(Int(log.volumeML)) mL")
                                Spacer()
                                Text(log.timestamp, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Recent Sleep") {
                    if sleepSessions.isEmpty {
                        Text("No sleep sessions yet")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(sleepSessions.prefix(3)) { session in
                            HStack {
                                if let dur = session.durationSeconds {
                                    Text("\(Int(dur / 60)) min")
                                } else {
                                    Text("In progress")
                                        .foregroundStyle(.indigo)
                                }
                                Spacer()
                                Text(session.startTime, style: .date)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Quick Actions") {
                    if actionLogs.isEmpty {
                        Text("No actions logged yet")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(actionLogs.prefix(5)) { log in
                            HStack {
                                Text(log.actionName)
                                Spacer()
                                Text(log.timestamp, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !medicationLogs.isEmpty {
                    Section("Medications") {
                        ForEach(medicationLogs.prefix(5)) { log in
                            HStack {
                                Text(log.medicationName)
                                Spacer()
                                Text(log.timestamp, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !foodEntries.isEmpty {
                    Section("Meals") {
                        ForEach(foodEntries.prefix(5)) { entry in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.summary ?? "Pending meal")
                                    .font(.caption)
                                if let cals = entry.estimatedCalories {
                                    Text("\(Int(cals)) kcal")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("History")
        }
    }

    private func syncNow() {
        isSyncing = true
        Task {
            await SyncQueueService.shared.syncAll(in: modelContext)
            isSyncing = false
            HapticService.click()
        }
    }
}

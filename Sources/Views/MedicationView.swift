import SwiftData
import SwiftUI

struct MedicationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<Medication> { $0.isActive },
        sort: \Medication.sortOrder
    ) private var medications: [Medication]
    @Query(sort: \MedicationLog.timestamp, order: .reverse) private var logs: [MedicationLog]

    @State private var lastLogged: MedicationLog?
    @State private var undoTask: Task<Void, Never>?

    private func todayCount(for medName: String) -> Int {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        return logs.filter {
            $0.medicationName.caseInsensitiveCompare(medName) == .orderedSame
                && $0.timestamp >= startOfDay
        }.count
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(medications) { med in
                    Button {
                        logMedication(med)
                    } label: {
                        HStack {
                            Image(systemName: "cross.case.fill")
                                .foregroundStyle(.green)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(med.name)
                                    .font(.callout)
                                if !med.dosage.isEmpty {
                                    Text(med.dosage)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            let count = todayCount(for: med.name)
                            if count > 0 {
                                Text("\(count)")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.green.opacity(0.25), in: Capsule())
                            }
                        }
                    }
                }

                if lastLogged != nil {
                    Button(role: .destructive) {
                        undoLastLog()
                    } label: {
                        Label("Undo Last Dose", systemImage: "arrow.uturn.backward")
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Meds")
        }
    }

    private func logMedication(_ med: Medication) {
        let entry = MedicationLog(medicationName: med.name, dosage: med.dosage)
        modelContext.insert(entry)
        try? modelContext.save()
        HapticService.success()

        lastLogged = entry
        undoTask?.cancel()
        undoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            lastLogged = nil
        }

        Task {
            await SyncQueueService.shared.syncBatchEvents(in: modelContext)
        }
    }

    private func undoLastLog() {
        undoTask?.cancel()
        guard let entry = lastLogged else { return }
        modelContext.delete(entry)
        try? modelContext.save()
        lastLogged = nil
        HapticService.click()
    }
}

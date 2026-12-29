import SwiftData
import SwiftUI

struct FoodVoiceView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FoodEntry.recordedAt, order: .reverse) private var entries: [FoodEntry]

    @StateObject private var recorder = AudioRecorderService()
    @State private var activeEntryId: UUID?
    @State private var errorBanner: String?

    private var pendingCount: Int {
        entries.filter { $0.status == .pendingUpload || $0.status == .processing || $0.status == .failed }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    Button {
                        toggleRecording()
                    } label: {
                        HStack {
                            Image(systemName: recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                                .font(.title3)
                            Text(recorder.isRecording ? "Stop & Parse" : "Record Meal")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(recorder.isRecording ? .red : .orange)

                    if pendingCount > 0 {
                        Text("\(pendingCount) pending upload")
                            .font(.caption2)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(.orange.opacity(0.25), in: Capsule())
                    }

                    if let errorBanner {
                        Text(errorBanner)
                            .font(.caption2)
                            .foregroundStyle(.red)
                    }

                    if !entries.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(entries.prefix(5)) { entry in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(entry.summary ?? statusLabel(entry.status))
                                            .font(.caption)
                                            .lineLimit(2)
                                        Spacer()
                                        if let cals = entry.estimatedCalories {
                                            Text("\(Int(cals))")
                                                .font(.caption2.bold())
                                                .foregroundStyle(.orange)
                                        }
                                    }
                                    if let err = entry.errorMessage, entry.status == .failed {
                                        Text(err)
                                            .font(.caption2)
                                            .foregroundStyle(.red)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(6)
                                .background(.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("Food")
        }
    }

    private func statusLabel(_ status: FoodSyncStatus) -> String {
        switch status {
        case .pendingUpload: return "Queued for upload"
        case .processing: return "Parsing meal..."
        case .parsed: return "Parsed"
        case .failed: return "Upload failed"
        }
    }

    private func toggleRecording() {
        errorBanner = nil
        if recorder.isRecording {
            stopAndQueueUpload()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        let entryId = UUID()
        Task {
            do {
                _ = try await recorder.startRecording(entryId: entryId)
                activeEntryId = entryId
                HapticService.start()
            } catch {
                errorBanner = error.localizedDescription
                HapticService.failure()
            }
        }
    }

    private func stopAndQueueUpload() {
        do {
            let fileName = try recorder.stopRecording()
            let entryId = activeEntryId ?? UUID()
            activeEntryId = nil
            HapticService.stop()

            let entry = FoodEntry(
                id: entryId,
                recordedAt: .now,
                eatenAt: .now,
                audioFileName: fileName,
                status: .pendingUpload
            )
            modelContext.insert(entry)
            try? modelContext.save()

            Task {
                await SyncQueueService.shared.uploadFoodEntry(entry, in: modelContext)
                if entry.status == .parsed {
                    HapticService.success()
                }
            }
        } catch {
            errorBanner = error.localizedDescription
            HapticService.failure()
        }
    }
}

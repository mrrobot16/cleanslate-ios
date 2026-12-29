import Foundation
import SwiftData

@MainActor
final class SyncQueueService {
    static let shared = SyncQueueService()
    private var isSyncing = false

    private init() {}

    func syncAll(in context: ModelContext) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        await syncBatchEvents(in: context)
        await syncPendingFoodEntries(in: context)
    }

    func syncBatchEvents(in context: ModelContext) async {
        let unsyncedWater = (try? context.fetch(
            FetchDescriptor<WaterLog>(predicate: #Predicate { !$0.syncedToBackend })
        )) ?? []
        let unsyncedSleep = (try? context.fetch(
            FetchDescriptor<SleepSession>(predicate: #Predicate { !$0.syncedToBackend })
        )) ?? []
        let unsyncedActions = (try? context.fetch(
            FetchDescriptor<QuickActionLog>(predicate: #Predicate { !$0.syncedToBackend })
        )) ?? []

        guard !unsyncedWater.isEmpty || !unsyncedSleep.isEmpty || !unsyncedActions.isEmpty else {
            return
        }

        let payload = BatchSyncRequestDTO(
            waterLogs: unsyncedWater.map {
                BatchWaterLogDTO(
                    clientId: $0.id.uuidString,
                    timestamp: $0.timestamp,
                    sipSize: $0.sipSize.rawValue,
                    volumeML: $0.volumeML
                )
            },
            sleepSessions: unsyncedSleep.map {
                BatchSleepSessionDTO(
                    clientId: $0.id.uuidString,
                    startTime: $0.startTime,
                    endTime: $0.endTime
                )
            },
            quickActionLogs: unsyncedActions.map {
                BatchQuickActionLogDTO(
                    clientId: $0.id.uuidString,
                    actionId: $0.actionId.uuidString,
                    actionName: $0.actionName,
                    timestamp: $0.timestamp
                )
            }
        )

        do {
            let resp = try await BackendClient.shared.syncBatch(payload)
            let syncedWaterSet = Set(resp.syncedWaterIds.map { $0.lowercased() })
            let syncedSleepSet = Set(resp.syncedSleepIds.map { $0.lowercased() })
            let syncedActionSet = Set(resp.syncedActionIds.map { $0.lowercased() })

            for item in unsyncedWater where syncedWaterSet.contains(item.id.uuidString.lowercased()) {
                item.syncedToBackend = true
            }
            for item in unsyncedSleep where syncedSleepSet.contains(item.id.uuidString.lowercased()) {
                item.syncedToBackend = true
            }
            for item in unsyncedActions where syncedActionSet.contains(item.id.uuidString.lowercased()) {
                item.syncedToBackend = true
            }
            try? context.save()
        } catch {
            // Leave unsynced for next retry.
        }
    }

    func syncPendingFoodEntries(in context: ModelContext) async {
        let allEntries = (try? context.fetch(FetchDescriptor<FoodEntry>())) ?? []
        let pending = allEntries.filter { $0.status == .pendingUpload || $0.status == .failed }

        for entry in pending {
            await uploadFoodEntry(entry, in: context)
        }
    }

    func uploadFoodEntry(_ entry: FoodEntry, in context: ModelContext) async {
        guard let fileName = entry.audioFileName else {
            entry.status = .failed
            entry.errorMessage = "Missing audio file"
            try? context.save()
            return
        }

        guard let url = try? AudioRecorderService.fileURL(for: fileName),
              let audioData = try? Data(contentsOf: url),
              !audioData.isEmpty
        else {
            entry.status = .failed
            entry.errorMessage = "Audio file unreadable"
            try? context.save()
            return
        }

        entry.status = .processing
        entry.errorMessage = nil
        try? context.save()

        do {
            let parsed = try await BackendClient.shared.parseFoodAudio(
                clientId: entry.id,
                recordedAt: entry.recordedAt,
                audioData: audioData
            )
            entry.rawTranscript = parsed.rawTranscript
            entry.summary = parsed.summary
            entry.eatenAt = parsed.eatenAt
            entry.estimatedCalories = parsed.estimatedCalories
            entry.itemsJSON = try? JSONEncoder().encode(parsed.items)
            entry.status = .parsed
            entry.errorMessage = nil
            entry.audioFileName = nil
            try? context.save()

            AudioRecorderService.deleteAudioFile(named: fileName)
        } catch {
            entry.status = .failed
            entry.errorMessage = error.localizedDescription
            try? context.save()
        }
    }
}

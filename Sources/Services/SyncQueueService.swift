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
        await pullAndReconcile(in: context)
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
        let unsyncedMeds = (try? context.fetch(
            FetchDescriptor<MedicationLog>(predicate: #Predicate { !$0.syncedToBackend })
        )) ?? []

        guard !unsyncedWater.isEmpty || !unsyncedSleep.isEmpty || !unsyncedActions.isEmpty || !unsyncedMeds.isEmpty else {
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
            },
            medicationLogs: unsyncedMeds.map {
                BatchMedicationLogDTO(
                    clientId: $0.id.uuidString,
                    medicationName: $0.medicationName,
                    dosage: $0.dosage,
                    timestamp: $0.timestamp
                )
            }
        )

        do {
            let resp = try await BackendClient.shared.syncBatch(payload)
            let syncedWaterSet = Set(resp.syncedWaterIds.map { $0.lowercased() })
            let syncedSleepSet = Set(resp.syncedSleepIds.map { $0.lowercased() })
            let syncedActionSet = Set(resp.syncedActionIds.map { $0.lowercased() })
            let syncedMedSet = Set(resp.syncedMedicationIds.map { $0.lowercased() })

            for item in unsyncedWater where syncedWaterSet.contains(item.id.uuidString.lowercased()) {
                item.syncedToBackend = true
            }
            for item in unsyncedSleep where syncedSleepSet.contains(item.id.uuidString.lowercased()) {
                item.syncedToBackend = true
            }
            for item in unsyncedActions where syncedActionSet.contains(item.id.uuidString.lowercased()) {
                item.syncedToBackend = true
            }
            for item in unsyncedMeds where syncedMedSet.contains(item.id.uuidString.lowercased()) {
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
            refreshWidgetCalories(in: context)

            AudioRecorderService.deleteAudioFile(named: fileName)
        } catch {
            entry.status = .failed
            entry.errorMessage = error.localizedDescription
            try? context.save()
        }
    }

    func pullAndReconcile(in context: ModelContext, days: Int = 30) async {
        guard let snapshot = try? await BackendClient.shared.fetchSnapshot(days: days) else {
            return
        }
        reconcile(snapshot: snapshot, in: context)
    }

    func reconcile(snapshot: SyncSnapshotResponseDTO, in context: ModelContext) {

        // 1. Water logs
        let serverWaterIds = Set(snapshot.waterLogs.map { $0.clientId.lowercased() })
        let localWater = (try? context.fetch(FetchDescriptor<WaterLog>())) ?? []
        let localWaterById = Dictionary(uniqueKeysWithValues: localWater.map { ($0.id.uuidString.lowercased(), $0) })

        for item in localWater where item.syncedToBackend && !serverWaterIds.contains(item.id.uuidString.lowercased()) {
            context.delete(item)
        }
        for dto in snapshot.waterLogs {
            let key = dto.clientId.lowercased()
            if localWaterById[key] == nil, let uuid = UUID(uuidString: dto.clientId) {
                let sipSize = SipSize(rawValue: dto.sipSize) ?? .medium
                context.insert(WaterLog(
                    id: uuid,
                    timestamp: dto.timestamp,
                    sipSize: sipSize,
                    volumeML: dto.volumeML,
                    syncedToHealthKit: false,
                    syncedToBackend: true
                ))
            }
        }

        // 2. Sleep sessions
        let serverSleepIds = Set(snapshot.sleepSessions.map { $0.clientId.lowercased() })
        let localSleep = (try? context.fetch(FetchDescriptor<SleepSession>())) ?? []
        let localSleepById = Dictionary(uniqueKeysWithValues: localSleep.map { ($0.id.uuidString.lowercased(), $0) })

        for item in localSleep where item.syncedToBackend && !serverSleepIds.contains(item.id.uuidString.lowercased()) {
            context.delete(item)
        }
        for dto in snapshot.sleepSessions {
            let key = dto.clientId.lowercased()
            if localSleepById[key] == nil, let uuid = UUID(uuidString: dto.clientId) {
                context.insert(SleepSession(
                    id: uuid,
                    startTime: dto.startTime,
                    endTime: dto.endTime,
                    syncedToHealthKit: false,
                    syncedToBackend: true
                ))
            }
        }

        // 3. Quick action logs
        let serverActionIds = Set(snapshot.quickActionLogs.map { $0.clientId.lowercased() })
        let localActions = (try? context.fetch(FetchDescriptor<QuickActionLog>())) ?? []
        let localActionsById = Dictionary(uniqueKeysWithValues: localActions.map { ($0.id.uuidString.lowercased(), $0) })

        for item in localActions where item.syncedToBackend && !serverActionIds.contains(item.id.uuidString.lowercased()) {
            context.delete(item)
        }
        for dto in snapshot.quickActionLogs {
            let key = dto.clientId.lowercased()
            if localActionsById[key] == nil,
               let uuid = UUID(uuidString: dto.clientId),
               let actionUuid = UUID(uuidString: dto.actionId)
            {
                context.insert(QuickActionLog(
                    id: uuid,
                    actionId: actionUuid,
                    actionName: dto.actionName,
                    timestamp: dto.timestamp,
                    syncedToBackend: true
                ))
            }
        }

        // 4. Medication logs
        let serverMedIds = Set(snapshot.medicationLogs.map { $0.clientId.lowercased() })
        let localMeds = (try? context.fetch(FetchDescriptor<MedicationLog>())) ?? []
        let localMedsById = Dictionary(uniqueKeysWithValues: localMeds.map { ($0.id.uuidString.lowercased(), $0) })

        for item in localMeds where item.syncedToBackend && !serverMedIds.contains(item.id.uuidString.lowercased()) {
            context.delete(item)
        }
        for dto in snapshot.medicationLogs {
            let key = dto.clientId.lowercased()
            if localMedsById[key] == nil, let uuid = UUID(uuidString: dto.clientId) {
                context.insert(MedicationLog(
                    id: uuid,
                    medicationName: dto.medicationName,
                    dosage: dto.dosage,
                    timestamp: dto.timestamp,
                    syncedToBackend: true
                ))
            }
        }

        // 5. Food entries
        let serverFoodIds = Set(snapshot.foodEntries.map { $0.clientId.lowercased() })
        let localFood = (try? context.fetch(FetchDescriptor<FoodEntry>())) ?? []
        let localFoodById = Dictionary(uniqueKeysWithValues: localFood.map { ($0.id.uuidString.lowercased(), $0) })

        for item in localFood where item.status == .parsed && !serverFoodIds.contains(item.id.uuidString.lowercased()) {
            context.delete(item)
        }
        for dto in snapshot.foodEntries {
            let key = dto.clientId.lowercased()
            if localFoodById[key] == nil, let uuid = UUID(uuidString: dto.clientId) {
                let itemsData = try? JSONEncoder().encode(dto.items)
                context.insert(FoodEntry(
                    id: uuid,
                    recordedAt: dto.eatenAt,
                    eatenAt: dto.eatenAt,
                    audioFileName: nil,
                    status: .parsed,
                    rawTranscript: dto.rawTranscript,
                    summary: dto.summary,
                    itemsJSON: itemsData,
                    estimatedCalories: dto.estimatedCalories,
                    errorMessage: nil
                ))
            }
        }

        try? context.save()
        refreshWidgetCalories(in: context)
    }

    private func refreshWidgetCalories(in context: ModelContext) {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        let entries = (try? context.fetch(FetchDescriptor<FoodEntry>())) ?? []
        let total = entries
            .filter { $0.eatenAt >= startOfDay }
            .compactMap(\.estimatedCalories)
            .reduce(0, +)
        SharedWidgetStore.saveTodayCalories(total)
    }
}

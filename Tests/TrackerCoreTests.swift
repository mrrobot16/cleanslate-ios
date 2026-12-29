import Foundation
import SwiftData
import XCTest
@testable import CleanSlate

@MainActor
final class TrackerCoreTests: XCTestCase {
    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([
            WaterLog.self,
            SleepSession.self,
            QuickAction.self,
            QuickActionLog.self,
            Medication.self,
            MedicationLog.self,
            FoodEntry.self,
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    func testSipVolumeConfigMath() {
        let config = SipVolumeConfig(smallML: 25.0, mediumML: 75.0, largeML: 150.0)
        XCTAssertEqual(config.volume(for: .small), 25.0)
        XCTAssertEqual(config.volume(for: .medium), 75.0)
        XCTAssertEqual(config.volume(for: .large), 150.0)

        let logs = [
            WaterLog(sipSize: .small, volumeML: config.volume(for: .small)),
            WaterLog(sipSize: .medium, volumeML: config.volume(for: .medium)),
            WaterLog(sipSize: .large, volumeML: config.volume(for: .large)),
        ]
        XCTAssertEqual(SipVolumeConfig.totalVolumeML(from: logs), 250.0, accuracy: 0.001)
    }

    func testSleepSessionFinishResetsSyncAndComputesDuration() {
        let start = Date(timeIntervalSince1970: 1_798_480_000)
        let session = SleepSession(startTime: start, endTime: nil, syncedToBackend: true)
        XCTAssertTrue(session.isActive)
        XCTAssertNil(session.durationSeconds)

        let end = start.addingTimeInterval(27_000) // 7.5 hours
        session.finish(at: end)
        XCTAssertFalse(session.isActive)
        XCTAssertFalse(session.syncedToBackend)
        XCTAssertEqual(session.durationSeconds ?? 0, 27_000, accuracy: 0.001)
    }

    func testQuickActionSeederUpsertsWithoutDuplicates() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        // Pre-insert one existing action
        context.insert(QuickAction(name: "Coffee", sfSymbol: "cup.and.saucer.fill", sortOrder: 0))
        try context.save()

        CleanSlateApp.seedDefaultQuickActionsIfNeeded(in: context)
        CleanSlateApp.seedDefaultQuickActionsIfNeeded(in: context)

        let all = try context.fetch(FetchDescriptor<QuickAction>())
        XCTAssertEqual(all.count, QuickAction.defaultActions().count)
        XCTAssertEqual(all.filter { $0.name == "Coffee" }.count, 1)
        XCTAssertTrue(all.contains { $0.name == "Caf Pill" })
    }

    func testFoodEntryDecodedItemsAndStatus() throws {
        let items = [
            FoodItemDTO(name: "Bone broth", quantity: "1 cup", calories: 45),
            FoodItemDTO(name: "Kiwi", quantity: "1 medium", calories: 42),
        ]
        let itemsData = try JSONEncoder().encode(items)
        let entry = FoodEntry(
            status: .parsed,
            rawTranscript: "Bone broth and kiwi",
            summary: "Bone broth, 1 kiwi",
            itemsJSON: itemsData,
            estimatedCalories: 87
        )
        XCTAssertEqual(entry.status, .parsed)
        XCTAssertEqual(entry.decodedItems, items)
    }

    func testBatchSyncRequestEncodingAndResponseDecoding() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let now = Date(timeIntervalSince1970: 1_798_488_000)
        let req = BatchSyncRequestDTO(
            waterLogs: [
                BatchWaterLogDTO(
                    clientId: "550e8400-e29b-41d4-a716-446655440000",
                    timestamp: now,
                    sipSize: "medium",
                    volumeML: 60.0
                )
            ],
            sleepSessions: [
                BatchSleepSessionDTO(
                    clientId: "550e8400-e29b-41d4-a716-446655440001",
                    startTime: now.addingTimeInterval(-3600),
                    endTime: now
                )
            ],
            quickActionLogs: [
                BatchQuickActionLogDTO(
                    clientId: "550e8400-e29b-41d4-a716-446655440002",
                    actionId: "550e8400-e29b-41d4-a716-446655440003",
                    actionName: "Coffee",
                    timestamp: now
                )
            ]
        )

        let encoded = try encoder.encode(req)
        let decoded = try decoder.decode(BatchSyncRequestDTO.self, from: encoded)
        XCTAssertEqual(decoded, req)

        let responseJSON = Data("""
        {
          "synced_water_ids": ["550e8400-e29b-41d4-a716-446655440000"],
          "synced_sleep_ids": ["550e8400-e29b-41d4-a716-446655440001"],
          "synced_action_ids": ["550e8400-e29b-41d4-a716-446655440002"]
        }
        """.utf8)
        let response = try decoder.decode(BatchSyncResponseDTO.self, from: responseJSON)
        XCTAssertEqual(response.syncedWaterIds, ["550e8400-e29b-41d4-a716-446655440000"])
        XCTAssertEqual(response.syncedSleepIds, ["550e8400-e29b-41d4-a716-446655440001"])
        XCTAssertEqual(response.syncedActionIds, ["550e8400-e29b-41d4-a716-446655440002"])
    }

    func testFoodParseResponseDecoding() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let json = Data("""
        {
          "client_id": "550e8400-e29b-41d4-a716-446655440000",
          "raw_transcript": "two eggs and toast",
          "summary": "2 eggs, 1 toast",
          "eaten_at": "2026-12-28T19:55:00Z",
          "estimated_calories": 340.0,
          "items": [
            { "name": "Eggs", "quantity": "2 large", "calories": 180.0 },
            { "name": "Toast", "quantity": "1 slice", "calories": 160.0 }
          ]
        }
        """.utf8)

        let parsed = try decoder.decode(FoodParseResponseDTO.self, from: json)
        XCTAssertEqual(parsed.summary, "2 eggs, 1 toast")
        XCTAssertEqual(parsed.estimatedCalories, 340.0, accuracy: 0.001)
        XCTAssertEqual(parsed.items.count, 2)
    }

    func testTwoWayReconciliationDeletesRemovedAndInsertsServerRecords() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 1_798_488_000)

        let deletedWaterId = UUID()
        let unsyncedWaterId = UUID()
        let serverFoodId = UUID()

        // Local already-synced water (deleted on MongoDB -> should be deleted locally)
        context.insert(WaterLog(id: deletedWaterId, timestamp: now, sipSize: .small, volumeML: 30, syncedToBackend: true))
        // Local unsynced water (offline -> must be preserved!)
        context.insert(WaterLog(id: unsyncedWaterId, timestamp: now, sipSize: .large, volumeML: 120, syncedToBackend: false))
        try context.save()

        let snapshot = SyncSnapshotResponseDTO(
            waterLogs: [],
            sleepSessions: [],
            quickActionLogs: [],
            foodEntries: [
                FoodParseResponseDTO(
                    clientId: serverFoodId.uuidString,
                    rawTranscript: "Apple and oatmeal",
                    summary: "1 apple, oatmeal",
                    eatenAt: now,
                    estimatedCalories: 250,
                    items: [FoodItemDTO(name: "Apple", quantity: "1", calories: 95)]
                )
            ]
        )

        SyncQueueService.shared.reconcile(snapshot: snapshot, in: context)

        let waterAfter = try context.fetch(FetchDescriptor<WaterLog>())
        XCTAssertEqual(waterAfter.map(\.id), [unsyncedWaterId])

        let foodAfter = try context.fetch(FetchDescriptor<FoodEntry>())
        XCTAssertEqual(foodAfter.count, 1)
        XCTAssertEqual(foodAfter.first?.id, serverFoodId)
        XCTAssertEqual(foodAfter.first?.summary, "1 apple, oatmeal")
    }
}

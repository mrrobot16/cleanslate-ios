import Foundation
import XCTest
@testable import WatchTracker

final class TrackerCoreTests: XCTestCase {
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
}

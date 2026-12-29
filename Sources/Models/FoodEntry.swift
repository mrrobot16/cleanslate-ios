import Foundation
import SwiftData

enum FoodSyncStatus: String, Codable, Sendable {
    case pendingUpload
    case processing
    case parsed
    case failed
}

struct FoodItemDTO: Codable, Equatable, Sendable, Identifiable {
    var id: String { "\(name)-\(quantity)-\(calories)" }
    let name: String
    let quantity: String
    let calories: Double
}

struct FoodParseResponseDTO: Codable, Equatable, Sendable {
    let clientId: String
    let rawTranscript: String
    let summary: String
    let eatenAt: Date
    let estimatedCalories: Double
    let items: [FoodItemDTO]

    enum CodingKeys: String, CodingKey {
        case clientId = "client_id"
        case rawTranscript = "raw_transcript"
        case summary
        case eatenAt = "eaten_at"
        case estimatedCalories = "estimated_calories"
        case items
    }
}

struct BatchWaterLogDTO: Codable, Equatable, Sendable {
    let clientId: String
    let timestamp: Date
    let sipSize: String
    let volumeML: Double

    enum CodingKeys: String, CodingKey {
        case clientId = "client_id"
        case timestamp
        case sipSize = "sip_size"
        case volumeML = "volume_ml"
    }
}

struct BatchSleepSessionDTO: Codable, Equatable, Sendable {
    let clientId: String
    let startTime: Date
    let endTime: Date?

    enum CodingKeys: String, CodingKey {
        case clientId = "client_id"
        case startTime = "start_time"
        case endTime = "end_time"
    }
}

struct BatchQuickActionLogDTO: Codable, Equatable, Sendable {
    let clientId: String
    let actionId: String
    let actionName: String
    let timestamp: Date

    enum CodingKeys: String, CodingKey {
        case clientId = "client_id"
        case actionId = "action_id"
        case actionName = "action_name"
        case timestamp
    }
}

struct BatchSyncRequestDTO: Codable, Equatable, Sendable {
    let waterLogs: [BatchWaterLogDTO]
    let sleepSessions: [BatchSleepSessionDTO]
    let quickActionLogs: [BatchQuickActionLogDTO]
    let medicationLogs: [BatchMedicationLogDTO]

    init(
        waterLogs: [BatchWaterLogDTO],
        sleepSessions: [BatchSleepSessionDTO],
        quickActionLogs: [BatchQuickActionLogDTO],
        medicationLogs: [BatchMedicationLogDTO] = []
    ) {
        self.waterLogs = waterLogs
        self.sleepSessions = sleepSessions
        self.quickActionLogs = quickActionLogs
        self.medicationLogs = medicationLogs
    }

    enum CodingKeys: String, CodingKey {
        case waterLogs = "water_logs"
        case sleepSessions = "sleep_sessions"
        case quickActionLogs = "quick_action_logs"
        case medicationLogs = "medication_logs"
    }
}

struct BatchSyncResponseDTO: Codable, Equatable, Sendable {
    let syncedWaterIds: [String]
    let syncedSleepIds: [String]
    let syncedActionIds: [String]
    let syncedMedicationIds: [String]

    enum CodingKeys: String, CodingKey {
        case syncedWaterIds = "synced_water_ids"
        case syncedSleepIds = "synced_sleep_ids"
        case syncedActionIds = "synced_action_ids"
        case syncedMedicationIds = "synced_medication_ids"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        syncedWaterIds = try c.decodeIfPresent([String].self, forKey: .syncedWaterIds) ?? []
        syncedSleepIds = try c.decodeIfPresent([String].self, forKey: .syncedSleepIds) ?? []
        syncedActionIds = try c.decodeIfPresent([String].self, forKey: .syncedActionIds) ?? []
        syncedMedicationIds = try c.decodeIfPresent([String].self, forKey: .syncedMedicationIds) ?? []
    }
}

struct SyncSnapshotResponseDTO: Codable, Equatable, Sendable {
    let waterLogs: [BatchWaterLogDTO]
    let sleepSessions: [BatchSleepSessionDTO]
    let quickActionLogs: [BatchQuickActionLogDTO]
    let medicationLogs: [BatchMedicationLogDTO]
    let foodEntries: [FoodParseResponseDTO]

    init(
        waterLogs: [BatchWaterLogDTO],
        sleepSessions: [BatchSleepSessionDTO],
        quickActionLogs: [BatchQuickActionLogDTO],
        medicationLogs: [BatchMedicationLogDTO] = [],
        foodEntries: [FoodParseResponseDTO]
    ) {
        self.waterLogs = waterLogs
        self.sleepSessions = sleepSessions
        self.quickActionLogs = quickActionLogs
        self.medicationLogs = medicationLogs
        self.foodEntries = foodEntries
    }

    enum CodingKeys: String, CodingKey {
        case waterLogs = "water_logs"
        case sleepSessions = "sleep_sessions"
        case quickActionLogs = "quick_action_logs"
        case medicationLogs = "medication_logs"
        case foodEntries = "food_entries"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        waterLogs = try c.decodeIfPresent([BatchWaterLogDTO].self, forKey: .waterLogs) ?? []
        sleepSessions = try c.decodeIfPresent([BatchSleepSessionDTO].self, forKey: .sleepSessions) ?? []
        quickActionLogs = try c.decodeIfPresent([BatchQuickActionLogDTO].self, forKey: .quickActionLogs) ?? []
        medicationLogs = try c.decodeIfPresent([BatchMedicationLogDTO].self, forKey: .medicationLogs) ?? []
        foodEntries = try c.decodeIfPresent([FoodParseResponseDTO].self, forKey: .foodEntries) ?? []
    }
}

@Model
final class FoodEntry {
    @Attribute(.unique) var id: UUID
    var recordedAt: Date
    var eatenAt: Date
    var audioFileName: String?
    var statusRaw: String
    var rawTranscript: String?
    var summary: String?
    var itemsJSON: Data?
    var estimatedCalories: Double?
    var errorMessage: String?

    var status: FoodSyncStatus {
        get { FoodSyncStatus(rawValue: statusRaw) ?? .pendingUpload }
        set { statusRaw = newValue.rawValue }
    }

    var decodedItems: [FoodItemDTO] {
        guard let itemsJSON else { return [] }
        return (try? JSONDecoder().decode([FoodItemDTO].self, from: itemsJSON)) ?? []
    }

    init(
        id: UUID = UUID(),
        recordedAt: Date = .now,
        eatenAt: Date = .now,
        audioFileName: String? = nil,
        status: FoodSyncStatus = .pendingUpload,
        rawTranscript: String? = nil,
        summary: String? = nil,
        itemsJSON: Data? = nil,
        estimatedCalories: Double? = nil,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.recordedAt = recordedAt
        self.eatenAt = eatenAt
        self.audioFileName = audioFileName
        self.statusRaw = status.rawValue
        self.rawTranscript = rawTranscript
        self.summary = summary
        self.itemsJSON = itemsJSON
        self.estimatedCalories = estimatedCalories
        self.errorMessage = errorMessage
    }
}

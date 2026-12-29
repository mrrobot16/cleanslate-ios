import Foundation
import SwiftData

enum SipSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case small
    case medium
    case large

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    var defaultVolumeML: Double {
        switch self {
        case .small: return 30.0
        case .medium: return 60.0
        case .large: return 120.0
        }
    }
}

struct SipVolumeConfig: Sendable, Equatable {
    var smallML: Double
    var mediumML: Double
    var largeML: Double

    static let `default` = SipVolumeConfig(smallML: 30.0, mediumML: 60.0, largeML: 120.0)

    func volume(for size: SipSize) -> Double {
        switch size {
        case .small: return smallML
        case .medium: return mediumML
        case .large: return largeML
        }
    }

    static func totalVolumeML(from logs: [WaterLog]) -> Double {
        logs.reduce(0.0) { $0 + $1.volumeML }
    }
}

@Model
final class WaterLog {
    @Attribute(.unique) var id: UUID
    var timestamp: Date
    var sipSizeRaw: String
    var volumeML: Double
    var syncedToHealthKit: Bool
    var syncedToBackend: Bool

    var sipSize: SipSize {
        get { SipSize(rawValue: sipSizeRaw) ?? .medium }
        set { sipSizeRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        timestamp: Date = .now,
        sipSize: SipSize,
        volumeML: Double,
        syncedToHealthKit: Bool = false,
        syncedToBackend: Bool = false
    ) {
        self.id = id
        self.timestamp = timestamp
        self.sipSizeRaw = sipSize.rawValue
        self.volumeML = volumeML
        self.syncedToHealthKit = syncedToHealthKit
        self.syncedToBackend = syncedToBackend
    }
}

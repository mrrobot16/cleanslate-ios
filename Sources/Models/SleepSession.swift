import Foundation
import SwiftData

@Model
final class SleepSession {
    @Attribute(.unique) var id: UUID
    var startTime: Date
    var endTime: Date?
    var syncedToHealthKit: Bool
    var syncedToBackend: Bool

    var isActive: Bool {
        endTime == nil
    }

    var durationSeconds: TimeInterval? {
        guard let endTime else { return nil }
        return max(0, endTime.timeIntervalSince(startTime))
    }

    init(
        id: UUID = UUID(),
        startTime: Date = .now,
        endTime: Date? = nil,
        syncedToHealthKit: Bool = false,
        syncedToBackend: Bool = false
    ) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.syncedToHealthKit = syncedToHealthKit
        self.syncedToBackend = syncedToBackend
    }

    func finish(at date: Date = .now) {
        self.endTime = date
        self.syncedToBackend = false
    }
}

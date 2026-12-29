import Foundation
import SwiftData

@Model
final class QuickActionLog {
    @Attribute(.unique) var id: UUID
    var actionId: UUID
    var actionName: String
    var timestamp: Date
    var syncedToBackend: Bool

    init(
        id: UUID = UUID(),
        actionId: UUID,
        actionName: String,
        timestamp: Date = .now,
        syncedToBackend: Bool = false
    ) {
        self.id = id
        self.actionId = actionId
        self.actionName = actionName
        self.timestamp = timestamp
        self.syncedToBackend = syncedToBackend
    }
}

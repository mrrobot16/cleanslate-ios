import Foundation
import SwiftData

@Model
final class QuickAction {
    @Attribute(.unique) var id: UUID
    var name: String
    var sfSymbol: String
    var isActive: Bool
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        name: String,
        sfSymbol: String,
        isActive: Bool = true,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.sfSymbol = sfSymbol
        self.isActive = isActive
        self.sortOrder = sortOrder
    }

    static func defaultActions() -> [QuickAction] {
        [
            QuickAction(name: "Coffee", sfSymbol: "cup.and.saucer.fill", sortOrder: 0),
            QuickAction(name: "Caf Pill", sfSymbol: "bolt.circle.fill", sortOrder: 1),
            QuickAction(name: "Supplements", sfSymbol: "pills.fill", sortOrder: 2),
            QuickAction(name: "Medication", sfSymbol: "cross.case.fill", sortOrder: 3),
            QuickAction(name: "Electrolytes", sfSymbol: "drop.triangle.fill", sortOrder: 4),
            QuickAction(name: "Creatine", sfSymbol: "flame.fill", sortOrder: 5),
            QuickAction(name: "Stretch", sfSymbol: "figure.flexibility", sortOrder: 6),
            QuickAction(name: "Sunlight", sfSymbol: "sun.max.fill", sortOrder: 7),
            QuickAction(name: "Workout", sfSymbol: "dumbbell.fill", sortOrder: 8),
            QuickAction(name: "Meditation", sfSymbol: "brain.head.profile", sortOrder: 9),
        ]
    }
}

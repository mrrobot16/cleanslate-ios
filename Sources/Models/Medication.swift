import Foundation
import SwiftData

struct BatchMedicationLogDTO: Codable, Equatable, Sendable {
    let clientId: String
    let medicationName: String
    let dosage: String
    let timestamp: Date

    enum CodingKeys: String, CodingKey {
        case clientId = "client_id"
        case medicationName = "medication_name"
        case dosage
        case timestamp
    }
}

@Model
final class Medication {
    @Attribute(.unique) var id: UUID
    var name: String
    var dosage: String
    var isActive: Bool
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        name: String,
        dosage: String = "",
        isActive: Bool = true,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.dosage = dosage
        self.isActive = isActive
        self.sortOrder = sortOrder
    }

    static func defaultMedications() -> [Medication] {
        [
            Medication(name: "Morning Meds", dosage: "1 dose", sortOrder: 0),
            Medication(name: "Evening Meds", dosage: "1 dose", sortOrder: 1),
            Medication(name: "Vitamin D", dosage: "2000 IU", sortOrder: 2),
        ]
    }
}

@Model
final class MedicationLog {
    @Attribute(.unique) var id: UUID
    var medicationName: String
    var dosage: String
    var timestamp: Date
    var syncedToBackend: Bool

    init(
        id: UUID = UUID(),
        medicationName: String,
        dosage: String = "",
        timestamp: Date = .now,
        syncedToBackend: Bool = false
    ) {
        self.id = id
        self.medicationName = medicationName
        self.dosage = dosage
        self.timestamp = timestamp
        self.syncedToBackend = syncedToBackend
    }
}

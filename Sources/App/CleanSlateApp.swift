import SwiftData
import SwiftUI

@main
struct CleanSlateApp: App {
    @Environment(\.scenePhase) private var scenePhase
    let modelContainer: ModelContainer

    init() {
        do {
            let schema = Schema([
                WaterLog.self,
                SleepSession.self,
                QuickAction.self,
                QuickActionLog.self,
                Medication.self,
                MedicationLog.self,
                FoodEntry.self,
            ])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            let container = try ModelContainer(for: schema, configurations: [config])
            Self.seedDefaultQuickActionsIfNeeded(in: container.mainContext)
            Self.seedDefaultMedicationsIfNeeded(in: container.mainContext)
            self.modelContainer = container
        } catch {
            fatalError("Failed to initialize ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .modelContainer(modelContainer)
                .task {
                    await SyncQueueService.shared.syncAll(in: modelContainer.mainContext)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task {
                            await SyncQueueService.shared.syncAll(in: modelContainer.mainContext)
                        }
                    }
                }
        }
    }

    @MainActor
    static func seedDefaultQuickActionsIfNeeded(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<QuickAction>())) ?? []
        let existingNames = Set(existing.map { $0.name.lowercased() })

        var inserted = false
        for action in QuickAction.defaultActions() {
            if !existingNames.contains(action.name.lowercased()) {
                context.insert(action)
                inserted = true
            }
        }
        if inserted {
            try? context.save()
        }
    }

    @MainActor
    static func seedDefaultMedicationsIfNeeded(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        let existingNames = Set(existing.map { $0.name.lowercased() })

        var inserted = false
        for med in Medication.defaultMedications() {
            if !existingNames.contains(med.name.lowercased()) {
                context.insert(med)
                inserted = true
            }
        }
        if inserted {
            try? context.save()
        }
    }
}

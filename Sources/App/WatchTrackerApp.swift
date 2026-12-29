import SwiftData
import SwiftUI

@main
struct WatchTrackerApp: App {
    let modelContainer: ModelContainer

    init() {
        do {
            let schema = Schema([
                WaterLog.self,
                SleepSession.self,
                QuickAction.self,
                QuickActionLog.self,
                FoodEntry.self,
            ])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            let container = try ModelContainer(for: schema, configurations: [config])
            Self.seedDefaultQuickActionsIfNeeded(in: container.mainContext)
            self.modelContainer = container
        } catch {
            fatalError("Failed to initialize ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .modelContainer(modelContainer)
        }
    }

    @MainActor
    private static func seedDefaultQuickActionsIfNeeded(in context: ModelContext) {
        let descriptor = FetchDescriptor<QuickAction>()
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else { return }

        for action in QuickAction.defaultActions() {
            context.insert(action)
        }
        try? context.save()
    }
}

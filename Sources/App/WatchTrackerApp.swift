import SwiftData
import SwiftUI

@main
struct WatchTrackerApp: App {
    @Environment(\.scenePhase) private var scenePhase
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

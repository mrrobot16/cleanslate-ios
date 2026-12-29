import SwiftData
import SwiftUI

struct QuickActionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<QuickAction> { $0.isActive },
        sort: \QuickAction.sortOrder
    ) private var actions: [QuickAction]
    @Query(sort: \QuickActionLog.timestamp, order: .reverse) private var logs: [QuickActionLog]

    private func todayCount(for actionId: UUID) -> Int {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        return logs.filter { $0.actionId == actionId && $0.timestamp >= startOfDay }.count
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(actions) { action in
                    Button {
                        logAction(action)
                    } label: {
                        HStack {
                            Image(systemName: action.sfSymbol)
                                .foregroundStyle(.yellow)
                            Text(action.name)
                            Spacer()
                            let count = todayCount(for: action.id)
                            if count > 0 {
                                Text("\(count)")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.yellow.opacity(0.25), in: Capsule())
                            }
                        }
                    }
                }
            }
            .navigationTitle("Quick")
        }
    }

    private func logAction(_ action: QuickAction) {
        let entry = QuickActionLog(actionId: action.id, actionName: action.name)
        modelContext.insert(entry)
        try? modelContext.save()
        HapticService.directionUp()
        Task {
            await SyncQueueService.shared.syncBatchEvents(in: modelContext)
        }
    }
}

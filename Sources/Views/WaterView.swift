import SwiftData
import SwiftUI

struct WaterView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WaterLog.timestamp, order: .reverse) private var allLogs: [WaterLog]

    @AppStorage("sipSmallML") private var smallML: Double = 30.0
    @AppStorage("sipMediumML") private var mediumML: Double = 60.0
    @AppStorage("sipLargeML") private var largeML: Double = 120.0

    @State private var lastLogged: WaterLog?
    @State private var undoTask: Task<Void, Never>?

    private var todayLogs: [WaterLog] {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        return allLogs.filter { $0.timestamp >= startOfDay }
    }

    private var todayTotalML: Double {
        SipVolumeConfig.totalVolumeML(from: todayLogs)
    }

    private var sipConfig: SipVolumeConfig {
        SipVolumeConfig(smallML: smallML, mediumML: mediumML, largeML: largeML)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    VStack(spacing: 2) {
                        Text("\(Int(todayTotalML)) mL")
                            .font(.title2.bold())
                            .foregroundStyle(.cyan)
                        Text("Today's Water")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    ForEach(SipSize.allCases) { size in
                        let volume = sipConfig.volume(for: size)
                        Button {
                            logSip(size: size, volumeML: volume)
                        } label: {
                            HStack {
                                Image(systemName: "drop.fill")
                                    .foregroundStyle(.cyan)
                                Text(size.displayName)
                                Spacer()
                                Text("\(Int(volume)) mL")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan.opacity(0.25))
                    }

                    if lastLogged != nil {
                        Button(role: .destructive) {
                            undoLastSip()
                        } label: {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                                .font(.caption)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("Water")
            .onAppear {
                SharedWidgetStore.saveTodayWaterML(todayTotalML)
            }
        }
    }

    private func logSip(size: SipSize, volumeML: Double) {
        let log = WaterLog(sipSize: size, volumeML: volumeML)
        modelContext.insert(log)
        try? modelContext.save()
        SharedWidgetStore.saveTodayWaterML(todayTotalML + volumeML)
        HapticService.click()

        let timestamp = log.timestamp
        Task {
            let saved = await HealthKitService.shared.saveWater(
                volumeML: volumeML,
                timestamp: timestamp
            )
            if saved {
                log.syncedToHealthKit = true
                try? modelContext.save()
            }
            await SyncQueueService.shared.syncBatchEvents(in: modelContext)
        }

        lastLogged = log
        undoTask?.cancel()
        undoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            lastLogged = nil
        }
    }

    private func undoLastSip() {
        undoTask?.cancel()
        guard let log = lastLogged else { return }
        modelContext.delete(log)
        try? modelContext.save()
        SharedWidgetStore.saveTodayWaterML(max(0, todayTotalML - log.volumeML))
        lastLogged = nil
        HapticService.click()
    }
}

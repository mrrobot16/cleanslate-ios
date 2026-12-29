import SwiftData
import SwiftUI

struct SleepTimerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SleepSession.startTime, order: .reverse) private var sessions: [SleepSession]

    private var activeSession: SleepSession? {
        sessions.first(where: { $0.endTime == nil })
    }

    private var lastCompleted: SleepSession? {
        sessions.first(where: { $0.endTime != nil })
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if let active = activeSession {
                    Image(systemName: "moon.zzz.fill")
                        .font(.title2)
                        .foregroundStyle(.indigo)

                    Text(active.startTime, style: .timer)
                        .font(.title3.monospacedDigit().bold())

                    Button(role: .destructive) {
                        stopSleep(active)
                    } label: {
                        Label("Stop Sleep", systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                } else {
                    Image(systemName: "bed.double.fill")
                        .font(.title2)
                        .foregroundStyle(.indigo)

                    if let last = lastCompleted, let dur = last.durationSeconds {
                        Text("Last: \(formatDuration(dur))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Ready to track")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        startSleep()
                    } label: {
                        Label("Start Sleep", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)
                }
            }
            .padding(.horizontal, 6)
            .navigationTitle("Sleep")
        }
    }

    private func startSleep() {
        let session = SleepSession(startTime: .now)
        modelContext.insert(session)
        try? modelContext.save()
        HapticService.start()
    }

    private func stopSleep(_ session: SleepSession) {
        session.finish(at: .now)
        try? modelContext.save()
        HapticService.stop()
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int(seconds) / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return "\(hours)h \(minutes)m"
    }
}

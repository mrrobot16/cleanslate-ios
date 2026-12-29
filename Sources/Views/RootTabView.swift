import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            WaterView()
                .tabItem { Label("Water", systemImage: "drop.fill") }
            SleepTimerView()
                .tabItem { Label("Sleep", systemImage: "bed.double.fill") }
            QuickActionsView()
                .tabItem { Label("Quick", systemImage: "bolt.fill") }
            NavigationStack {
                VStack(spacing: 8) {
                    Image(systemName: "mic.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.orange)
                    Text("Voice Food")
                        .font(.headline)
                    Text("Coming in Phase 6")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .navigationTitle("Food")
            }
            .tabItem { Label("Food", systemImage: "mic.fill") }
            HistoryView()
                .tabItem { Label("History", systemImage: "clock.fill") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gear") }
        }
    }
}

#Preview {
    RootTabView()
}

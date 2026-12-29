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
            MedicationView()
                .tabItem { Label("Meds", systemImage: "cross.case.fill") }
            FoodVoiceView()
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

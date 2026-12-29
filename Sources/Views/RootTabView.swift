import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            Text("Water")
                .tabItem { Label("Water", systemImage: "drop.fill") }
            Text("Sleep")
                .tabItem { Label("Sleep", systemImage: "bed.double.fill") }
            Text("Quick")
                .tabItem { Label("Quick", systemImage: "bolt.fill") }
            Text("Food")
                .tabItem { Label("Food", systemImage: "mic.fill") }
            Text("History")
                .tabItem { Label("History", systemImage: "clock.fill") }
            Text("Settings")
                .tabItem { Label("Settings", systemImage: "gear") }
        }
    }
}

#Preview {
    RootTabView()
}

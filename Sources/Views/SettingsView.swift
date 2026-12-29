import SwiftUI

struct SettingsView: View {
    @AppStorage("sipSmallML") private var smallML: Double = 30.0
    @AppStorage("sipMediumML") private var mediumML: Double = 60.0
    @AppStorage("sipLargeML") private var largeML: Double = 120.0

    var body: some View {
        NavigationStack {
            Form {
                Section("Sip Volumes (mL)") {
                    Stepper("Small: \(Int(smallML))", value: $smallML, in: 10...150, step: 5)
                    Stepper("Medium: \(Int(mediumML))", value: $mediumML, in: 20...300, step: 10)
                    Stepper("Large: \(Int(largeML))", value: $largeML, in: 50...500, step: 10)
                }
            }
            .navigationTitle("Settings")
        }
    }
}

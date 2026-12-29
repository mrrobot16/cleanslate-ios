import Foundation
import WidgetKit

enum SharedWidgetStore {
    static let appGroupID = "group.com.cleanslated.watch"
    private static let waterMLKey = "todayWaterML"
    private static let waterDayKey = "todayWaterDay"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    private static func dayStamp(for date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(comps.year ?? 0)-\(comps.month ?? 0)-\(comps.day ?? 0)"
    }

    static func saveTodayWaterML(_ ml: Double, date: Date = .now) {
        guard let defaults else { return }
        defaults.set(ml, forKey: waterMLKey)
        defaults.set(dayStamp(for: date), forKey: waterDayKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func loadTodayWaterML(for date: Date = .now) -> Double {
        guard let defaults else { return 0 }
        guard defaults.string(forKey: waterDayKey) == dayStamp(for: date) else {
            return 0
        }
        return defaults.double(forKey: waterMLKey)
    }
}

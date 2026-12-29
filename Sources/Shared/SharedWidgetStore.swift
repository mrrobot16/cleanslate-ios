import Foundation
import WidgetKit

enum SharedWidgetStore {
    static let appGroupID = "group.com.cleanslate.watch"
    private static let waterMLKey = "todayWaterML"
    private static let waterDayKey = "todayWaterDay"
    private static let caloriesKey = "todayCalories"
    private static let caloriesDayKey = "todayCaloriesDay"
    private static let activeSleepStartKey = "activeSleepStart"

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

    static func saveTodayCalories(_ kcal: Double, date: Date = .now) {
        guard let defaults else { return }
        defaults.set(kcal, forKey: caloriesKey)
        defaults.set(dayStamp(for: date), forKey: caloriesDayKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func loadTodayCalories(for date: Date = .now) -> Double {
        guard let defaults else { return 0 }
        guard defaults.string(forKey: caloriesDayKey) == dayStamp(for: date) else {
            return 0
        }
        return defaults.double(forKey: caloriesKey)
    }

    static func saveActiveSleepStart(_ start: Date?) {
        guard let defaults else { return }
        if let start {
            defaults.set(start.timeIntervalSince1970, forKey: activeSleepStartKey)
        } else {
            defaults.removeObject(forKey: activeSleepStartKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func loadActiveSleepStart() -> Date? {
        guard let defaults, defaults.object(forKey: activeSleepStartKey) != nil else {
            return nil
        }
        let ts = defaults.double(forKey: activeSleepStartKey)
        return ts > 0 ? Date(timeIntervalSince1970: ts) : nil
    }
}

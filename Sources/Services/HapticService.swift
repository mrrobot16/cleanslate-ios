import WatchKit

@MainActor
enum HapticService {
    static func click() {
        WKInterfaceDevice.current().play(.click)
    }

    static func directionUp() {
        WKInterfaceDevice.current().play(.directionUp)
    }

    static func success() {
        WKInterfaceDevice.current().play(.success)
    }

    static func failure() {
        WKInterfaceDevice.current().play(.failure)
    }

    static func start() {
        WKInterfaceDevice.current().play(.start)
    }

    static func stop() {
        WKInterfaceDevice.current().play(.stop)
    }
}

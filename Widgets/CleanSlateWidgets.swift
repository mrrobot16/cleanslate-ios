import SwiftUI
import WidgetKit

struct CleanSlateEntry: TimelineEntry {
    let date: Date
    let activeSleepStart: Date?
    let todayCalories: Double
}

struct CleanSlateProvider: TimelineProvider {
    func placeholder(in context: Context) -> CleanSlateEntry {
        CleanSlateEntry(date: .now, activeSleepStart: nil, todayCalories: 1240)
    }

    func getSnapshot(in context: Context, completion: @escaping (CleanSlateEntry) -> Void) {
        completion(
            CleanSlateEntry(
                date: .now,
                activeSleepStart: SharedWidgetStore.loadActiveSleepStart(),
                todayCalories: SharedWidgetStore.loadTodayCalories()
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CleanSlateEntry>) -> Void) {
        let entry = CleanSlateEntry(
            date: .now,
            activeSleepStart: SharedWidgetStore.loadActiveSleepStart(),
            todayCalories: SharedWidgetStore.loadTodayCalories()
        )
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: .now)
            ?? .now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct CleanSlateComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CleanSlateEntry

    private var kcalInt: Int {
        Int(entry.todayCalories.rounded())
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                if let sleepStart = entry.activeSleepStart {
                    VStack(spacing: 1) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.caption2)
                            .foregroundStyle(.indigo)
                        Text(sleepStart, style: .timer)
                            .font(.system(.caption2, design: .rounded).monospacedDigit().bold())
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.6)
                    }
                } else {
                    VStack(spacing: 1) {
                        Image(systemName: "flame.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                        Text("\(kcalInt)")
                            .font(.system(.caption2, design: .rounded).bold())
                            .minimumScaleFactor(0.7)
                    }
                }
            }
        case .accessoryCorner:
            if let sleepStart = entry.activeSleepStart {
                Image(systemName: "moon.zzz.fill")
                    .font(.title3)
                    .foregroundStyle(.indigo)
                    .widgetLabel {
                        Text(sleepStart, style: .timer)
                    }
            } else {
                Image(systemName: "flame.fill")
                    .font(.title3)
                    .foregroundStyle(.orange)
                    .widgetLabel {
                        Text("\(kcalInt) kcal")
                    }
            }
        case .accessoryInline:
            if let sleepStart = entry.activeSleepStart {
                Label {
                    Text(sleepStart, style: .timer)
                } icon: {
                    Image(systemName: "moon.zzz.fill")
                }
            } else {
                Label("\(kcalInt) kcal", systemImage: "flame.fill")
            }
        case .accessoryRectangular:
            if let sleepStart = entry.activeSleepStart {
                HStack(spacing: 8) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.title3)
                        .foregroundStyle(.indigo)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Time in Bed")
                            .font(.caption.bold())
                        Text(sleepStart, style: .timer)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.title3)
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("CleanSlate")
                            .font(.caption.bold())
                        Text("\(kcalInt) kcal today")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
        default:
            Text("\(kcalInt) kcal")
        }
    }
}

@main
struct CleanSlateComplicationWidget: Widget {
    let kind = "CleanSlateComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CleanSlateProvider()) { entry in
            CleanSlateComplicationView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("CleanSlate")
        .description("Shows live sleep timer when active, or today's calories.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryCorner,
            .accessoryRectangular,
            .accessoryInline,
        ])
    }
}

import SwiftUI
import WidgetKit

struct CleanSlateEntry: TimelineEntry {
    let date: Date
    let todayWaterML: Double
}

struct CleanSlateProvider: TimelineProvider {
    func placeholder(in context: Context) -> CleanSlateEntry {
        CleanSlateEntry(date: .now, todayWaterML: 420)
    }

    func getSnapshot(in context: Context, completion: @escaping (CleanSlateEntry) -> Void) {
        completion(CleanSlateEntry(date: .now, todayWaterML: SharedWidgetStore.loadTodayWaterML()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CleanSlateEntry>) -> Void) {
        let entry = CleanSlateEntry(date: .now, todayWaterML: SharedWidgetStore.loadTodayWaterML())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? .now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct CleanSlateComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CleanSlateEntry

    private var waterText: String {
        "\(Int(entry.todayWaterML))mL"
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "drop.fill")
                        .font(.caption2)
                        .foregroundStyle(.green)
                    Text("\(Int(entry.todayWaterML))")
                        .font(.system(.caption2, design: .rounded).bold())
                        .minimumScaleFactor(0.7)
                }
            }
        case .accessoryCorner:
            Image(systemName: "drop.fill")
                .font(.title3)
                .foregroundStyle(.green)
                .widgetLabel {
                    Text(waterText)
                }
        case .accessoryInline:
            Label("CleanSlate \(waterText)", systemImage: "drop.fill")
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "drop.fill")
                    .font(.title3)
                    .foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("CleanSlate")
                        .font(.caption.bold())
                    Text("Water: \(waterText)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        default:
            Text(waterText)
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
        .description("Quickly launch CleanSlate and view today's water intake.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryCorner,
            .accessoryRectangular,
            .accessoryInline,
        ])
    }
}

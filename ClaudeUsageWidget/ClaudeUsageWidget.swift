import WidgetKit
import SwiftUI

struct UsageEntry: TimelineEntry {
    let date: Date
    let snapshot: UsageSnapshot?
}

struct UsageProvider: TimelineProvider {
    nonisolated func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: Date(), snapshot: .placeholder)
    }

    nonisolated func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        let snapshot = context.isPreview ? .placeholder : (SharedStore.loadSnapshot() ?? .placeholder)
        completion(UsageEntry(date: Date(), snapshot: snapshot))
    }

    nonisolated func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let now = Date()
        let entry = UsageEntry(date: now, snapshot: SharedStore.loadSnapshot())
        let refreshAt = now.addingTimeInterval(300)
        completion(Timeline(entries: [entry], policy: .after(refreshAt)))
    }
}

struct ClaudeUsageWidget: Widget {
    let kind: String = "ClaudeUsageWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UsageProvider()) { entry in
            ClaudeUsageWidgetEntryView(entry: entry)
                .containerBackground(.regularMaterial, for: .widget)
        }
        .configurationDisplayName("Claude Usage")
        .description("Shows your current Claude.ai usage.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ClaudeUsageWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsageEntry

    var body: some View {
        switch family {
        case .systemSmall:
            SmallUsageView(snapshot: entry.snapshot, now: entry.date)
        default:
            MediumUsageView(snapshot: entry.snapshot, now: entry.date)
        }
    }
}

private struct SmallUsageView: View {
    let snapshot: UsageSnapshot?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Claude")
                .font(.caption2)
                .foregroundStyle(.secondary)
            if let snap = snapshot {
                let pace = UsagePace(
                    utilization: snap.sessionUtilization,
                    resetsAt: snap.sessionResetsAt,
                    window: .session,
                    now: now
                )
                Text("\(pace.usedPercent)%")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(pace.barColor)
                Text("Session (5h)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if let resets = snap.sessionResetsAt {
                    Text("Resets \(formatTime(resets))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } else {
                Text("–")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                Text("Open app to sign in")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct MediumUsageView: View {
    let snapshot: UsageSnapshot?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Claude Usage")
                .font(.caption)
                .foregroundStyle(.secondary)

            if let snap = snapshot {
                MetricBar(
                    title: "Session (5h)",
                    pace: UsagePace(utilization: snap.sessionUtilization, resetsAt: snap.sessionResetsAt, window: .session, now: now)
                )
                MetricBar(
                    title: "Weekly (7d)",
                    pace: UsagePace(utilization: snap.weeklyUtilization, resetsAt: snap.weeklyResetsAt, window: .weekly, now: now)
                )
                if let sonnet = snap.weeklySonnetUtilization {
                    MetricBar(
                        title: "Weekly Sonnet",
                        pace: UsagePace(utilization: sonnet, resetsAt: snap.weeklySonnetResetsAt, window: .weekly, now: now)
                    )
                }
                if let msg = snap.errorMessage {
                    Text(msg)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                }
            } else {
                Text("Open the app and paste your session cookie.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct MetricBar: View {
    let title: String
    let pace: UsagePace

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 0) {
                Text(title).font(.caption2)
                Spacer()
                Text("\(pace.usedPercent)%")
                    .foregroundStyle(pace.barColor)
                if let elapsed = pace.elapsedPercent {
                    Text(" · \(elapsed)% elapsed")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption2)
            .monospacedDigit()
            UsageBar(pace: pace)
        }
    }
}

private func formatTime(_ date: Date) -> String {
    let fmt = DateFormatter()
    fmt.timeStyle = .short
    return fmt.string(from: date)
}

import SwiftUI
import WidgetKit

nonisolated enum UsageWindow: Sendable {
    case session
    case weekly

    var duration: TimeInterval {
        switch self {
        case .session: 5 * 3600
        case .weekly: 7 * 24 * 3600
        }
    }
}

nonisolated struct UsagePace: Sendable, Equatable {
    let utilization: Double
    /// `nil` when the API gave no `resets_at`, e.g. no session is active yet.
    let elapsedFraction: Double?

    init(utilization: Double, resetsAt: Date?, window: UsageWindow, now: Date = Date()) {
        self.utilization = utilization
        if let resetsAt {
            let remaining = resetsAt.timeIntervalSince(now)
            self.elapsedFraction = min(max(1 - remaining / window.duration, 0), 1)
        } else {
            self.elapsedFraction = nil
        }
    }

    var usedFraction: Double { min(max(utilization / 100, 0), 1) }

    var isOverPace: Bool {
        guard let elapsedFraction else { return false }
        return usedFraction > elapsedFraction
    }

    var barColor: Color {
        if utilization >= 90 { return .red }
        guard elapsedFraction != nil else {
            // Without a window position, pace is unknown: fall back to fixed thresholds.
            return utilization < 70 ? .green : .orange
        }
        return isOverPace ? .yellow : .green
    }

    var usedPercent: Int { Int(utilization) }
    var elapsedPercent: Int? { elapsedFraction.map { Int($0 * 100) } }
}

struct UsageBar: View {
    let pace: UsagePace
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            Capsule()
                .fill(Color.gray.opacity(0.35))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(pace.barColor)
                        .frame(width: width * pace.usedFraction)
                        .widgetAccentable()
                }
                .overlay(alignment: .leading) {
                    if let elapsed = pace.elapsedFraction {
                        let markerWidth: CGFloat = 2
                        Rectangle()
                            .fill(Color.primary)
                            .frame(width: markerWidth, height: height + 4)
                            .offset(x: min(max(width * elapsed - markerWidth / 2, 0), width - markerWidth))
                    }
                }
        }
        .frame(height: height)
    }
}

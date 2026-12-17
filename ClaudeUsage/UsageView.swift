import SwiftUI

struct UsageView: View {
    @ObservedObject var manager: UsageManager
    let onSignIn: () -> Void
    @State private var cookieInput: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Claude Usage")
                .font(.headline)

            if let snap = manager.snapshot {
                UsageRow(
                    title: "Session (5h)",
                    utilization: snap.sessionUtilization,
                    resetsAt: snap.sessionResetsAt,
                    window: .session,
                    includeDateInReset: false
                )
                UsageRow(
                    title: "Weekly (7d)",
                    utilization: snap.weeklyUtilization,
                    resetsAt: snap.weeklyResetsAt,
                    window: .weekly,
                    includeDateInReset: true
                )
                if let sonnetUtil = snap.weeklySonnetUtilization {
                    UsageRow(
                        title: "Weekly Sonnet (7d)",
                        utilization: sonnetUtil,
                        resetsAt: snap.weeklySonnetResetsAt,
                        window: .weekly,
                        includeDateInReset: true
                    )
                }
                if let msg = snap.errorMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                HStack {
                    Text("Updated \(formatTime(snap.fetchedAt))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        Task { await manager.refresh() }
                    } label: {
                        if manager.isLoading {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("Refresh").font(.caption)
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(manager.isLoading)
                }
            } else {
                Text("Sign in to view your Claude.ai usage.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            }

            Divider()

            HStack {
                Button(manager.cookie.isEmpty ? "Sign in with Claude.ai" : "Re-sign in") {
                    onSignIn()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                if !manager.cookie.isEmpty {
                    Button("Sign out") {
                        manager.clearCookie()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            DisclosureGroup("Advanced: paste cookie manually") {
                cookieInputSection
                    .padding(.top, 4)
            }
            .font(.caption)

            HStack {
                Spacer()
                Button("Quit ClaudeUsage") { NSApp.terminate(nil) }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(width: 340)
    }

    private var cookieInputSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Paste the full cookie string from DevTools:")
                .font(.caption2)
                .foregroundStyle(.secondary)
            TextEditor(text: $cookieInput)
                .frame(height: 80)
                .font(.system(size: 11, design: .monospaced))
                .border(Color.secondary.opacity(0.3))
            HStack {
                Button("Save & Fetch") {
                    manager.saveCookie(cookieInput)
                    Task { await manager.refresh() }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(cookieInput.isEmpty)
            }
        }
        .padding(8)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(6)
    }

    private func formatTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.timeStyle = .short
        return fmt.string(from: date)
    }
}

struct UsageRow: View {
    let title: String
    let utilization: Double
    let resetsAt: Date?
    let window: UsageWindow
    var includeDateInReset: Bool

    var body: some View {
        let pace = UsagePace(utilization: utilization, resetsAt: resetsAt, window: window)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                if let resetsAt {
                    Text("Resets \(formatResetTime(resetsAt))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            UsageBar(pace: pace, height: 6)
            Text(summary(pace))
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .help(tooltip(pace))
    }

    private func summary(_ pace: UsagePace) -> String {
        guard let elapsed = pace.elapsedPercent else { return "\(pace.usedPercent)% used" }
        return "\(pace.usedPercent)% used · \(elapsed)% of time elapsed"
    }

    private func tooltip(_ pace: UsagePace) -> String {
        let remaining = max(100 - pace.usedPercent, 0)
        let base = "\(pace.usedPercent)% used · \(remaining)% left"
        guard let elapsed = pace.elapsedPercent else { return base }
        let paceNote = pace.isOverPace ? " (over pace)" : ""
        return "\(base) · marker shows \(elapsed)% of the window elapsed\(paceNote)"
    }

    private func formatResetTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        if includeDateInReset {
            fmt.dateFormat = "d MMM 'at' h:mm a"
            return "on \(fmt.string(from: date))"
        } else {
            fmt.timeStyle = .short
            return "at \(fmt.string(from: date))"
        }
    }
}

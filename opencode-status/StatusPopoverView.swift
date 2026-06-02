import SwiftUI
import AppKit

struct StatusPopoverView: View {
    @ObservedObject var monitor: LogMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: monitor.status.sfSymbol)
                    .foregroundColor(monitor.status.color)
                    .font(.title3)
                Text("OpenCode")
                    .font(.headline)
                Spacer()
                Text(monitor.status.label)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(monitor.status.color.opacity(0.15))
                    .foregroundColor(monitor.status.color)
                    .cornerRadius(4)
            }

            Divider()

            if let start = monitor.sessionStart {
                DetailRow(icon: "timer", label: "Duration", value: formatDuration(from: start))
            }

            if let last = monitor.lastActivity {
                DetailRow(icon: "clock", label: "Last active", value: relativeTime(from: last))
            }

            if let path = monitor.sessionPath {
                DetailRow(icon: "folder", label: "Project", value: path)
            }

            if let message = monitor.latestMessage {
                DetailRow(icon: "text.bubble", label: "Latest", value: message)
            }

            if [.idle, .offline].contains(monitor.status) && monitor.latestMessage == nil {
                Text("No recent activity")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Divider()

            HStack(spacing: 8) {
                Button(action: focusTerminal) {
                    Label("Terminal", systemImage: "terminal")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                if let path = monitor.sessionPath {
                    Button(action: { openInFinder(path) }) {
                        Label("Finder", systemImage: "folder")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Button(action: quitApp) {
                    Label("Quit", systemImage: "power")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding()
        .frame(width: 300)
    }

    private func focusTerminal() {
        NSWorkspace.shared.openApplication(
            at: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"),
            configuration: NSWorkspace.OpenConfiguration()
        )
    }

    private func openInFinder(_ relativePath: String) {
        var path = relativePath
        if path.hasPrefix("~") {
            path = FileManager.default.homeDirectoryForCurrentUser.path + path.dropFirst()
        }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}

// MARK: - Detail row

struct DetailRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .frame(width: 16)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 60, alignment: .leading)
            Text(value)
                .font(.caption)
                .foregroundColor(.primary)
                .lineLimit(2)
        }
    }
}

// MARK: - Formatters

func formatDuration(from start: Date) -> String {
    let interval = Date().timeIntervalSince(start)
    if interval < 60 { return "\(Int(interval))s" }
    if interval < 3600 { return "\(Int(interval / 60))m" }
    return "\(Int(interval / 3600))h \(Int((interval.truncatingRemainder(dividingBy: 3600)) / 60))m"
}

func relativeTime(from date: Date) -> String {
    let interval = Date().timeIntervalSince(date)
    if interval < 5 { return "just now" }
    if interval < 60 { return "\(Int(interval))s ago" }
    if interval < 3600 { return "\(Int(interval / 60))m ago" }
    return "\(Int(interval / 3600))h ago"
}

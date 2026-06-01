import SwiftUI

struct StatusBarIconView: View {
    @ObservedObject var monitor: LogMonitor

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: monitor.status.sfSymbol)
                .foregroundColor(monitor.status.color)
                .font(.system(size: 12, weight: .medium))
                .symbolEffect(.pulse, options: .repeating, value: monitor.status == .busy || monitor.status == .needsInput)
                .contentTransition(.symbolEffect(.replace))

            if monitor.status == .busy || monitor.status == .needsInput {
                Text(monitor.status.label.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(monitor.status.color)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 22)
    }
}

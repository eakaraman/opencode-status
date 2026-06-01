import SwiftUI

struct StatusBarWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 22
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct StatusBarIconView: View {
    @ObservedObject var monitor: LogMonitor
    var onWidthChange: ((CGFloat) -> Void)? = nil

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
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: StatusBarWidthKey.self, value: geo.size.width)
            }
        )
        .onPreferenceChange(StatusBarWidthKey.self) { width in
            onWidthChange?(width)
        }
    }
}

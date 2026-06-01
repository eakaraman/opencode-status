import SwiftUI

enum AgentStatus: Equatable {
    case idle
    case busy
    case needsInput
    case offline

    var sfSymbol: String {
        switch self {
        case .idle: return "circle.fill"
        case .busy: return "circle.dotted"
        case .needsInput: return "exclamationmark.circle.fill"
        case .offline: return "circle.slash"
        }
    }

    var color: Color {
        switch self {
        case .idle: return Color(red: 0.64, green: 0.75, blue: 0.55)
        case .busy: return Color(red: 0.92, green: 0.80, blue: 0.55)
        case .needsInput: return Color(red: 0.75, green: 0.38, blue: 0.42)
        case .offline: return .gray
        }
    }

    var label: String {
        switch self {
        case .idle: return "Idle"
        case .busy: return "Busy"
        case .needsInput: return "Needs Input"
        case .offline: return "Offline"
        }
    }
}

import Foundation

// @MX:NOTE: AppStatus represents the current application state for UI feedback
// @MX:SPEC: SPEC-INLINE-002

/// Application status for menu bar icon and UI state
enum AppStatus: String, Sendable, Equatable, CaseIterable {
    /// App is idle and ready for input
    case idle

    /// App is processing a transformation
    case processing

    /// App encountered an error
    case error

    // MARK: - Properties

    /// SF Symbol name for the status icon
    var icon: String {
        switch self {
        case .idle:
            return "brain"
        case .processing:
            return "ellipsis.circle"
        case .error:
            return "exclamationmark.triangle"
        }
    }

    /// Human-readable status description
    var description: String {
        switch self {
        case .idle:
            return "Ready"
        case .processing:
            return "Processing..."
        case .error:
            return "Error"
        }
    }

    /// Accessibility description for screen readers
    var accessibilityDescription: String {
        switch self {
        case .idle:
            return "Inline AI is ready"
        case .processing:
            return "Inline AI is processing your request"
        case .error:
            return "Inline AI encountered an error"
        }
    }
}

// MARK: - Extensions

extension AppStatus {
    /// Default status on app launch
    static let `default`: AppStatus = .idle
}

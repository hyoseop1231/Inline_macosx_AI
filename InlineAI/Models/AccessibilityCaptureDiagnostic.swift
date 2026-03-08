import CoreGraphics
import Foundation

enum AccessibilityCaptureDiagnosticStatus: String, Sendable, Equatable {
    case captured
    case missingSelectedTextRange
    case unavailableRuntimeContext

    var label: String {
        switch self {
        case .captured:
            return "Captured"
        case .missingSelectedTextRange:
            return "Missing Range"
        case .unavailableRuntimeContext:
            return "Missing Geometry"
        }
    }
}

struct AccessibilityCaptureDiagnostic: Identifiable, Sendable, Equatable {
    let id: UUID
    let timestamp: Date
    let bundleID: String
    let processID: pid_t
    let windowTitle: String?
    let selectionCharacterCount: Int
    let rangeLocation: Int?
    let rangeLength: Int?
    let containerUTF16Length: Int?
    let selectionBoundsInScreen: CGRect?
    let popupAnchorRectInScreen: CGRect?
    let status: AccessibilityCaptureDiagnosticStatus

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        bundleID: String,
        processID: pid_t,
        windowTitle: String?,
        selectionCharacterCount: Int,
        rangeLocation: Int?,
        rangeLength: Int?,
        containerUTF16Length: Int?,
        selectionBoundsInScreen: CGRect?,
        popupAnchorRectInScreen: CGRect?,
        status: AccessibilityCaptureDiagnosticStatus
    ) {
        self.id = id
        self.timestamp = timestamp
        self.bundleID = bundleID
        self.processID = processID
        self.windowTitle = windowTitle
        self.selectionCharacterCount = selectionCharacterCount
        self.rangeLocation = rangeLocation
        self.rangeLength = rangeLength
        self.containerUTF16Length = containerUTF16Length
        self.selectionBoundsInScreen = selectionBoundsInScreen
        self.popupAnchorRectInScreen = popupAnchorRectInScreen
        self.status = status
    }

    var sourceLabel: String {
        let titlePart = windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let titlePart, !titlePart.isEmpty {
            return "\(bundleID) · \(titlePart)"
        }
        return bundleID
    }

    var menuTitle: String {
        "\(status.label) · \(sourceLabel)"
    }

    var clipboardSummary: String {
        let formatter = ISO8601DateFormatter()
        let lines = [
            "timestamp=\(formatter.string(from: timestamp))",
            "bundleID=\(bundleID)",
            "processID=\(processID)",
            "windowTitle=\(windowTitle ?? "")",
            "status=\(status.rawValue)",
            "selectionCharacterCount=\(selectionCharacterCount)",
            "rangeLocation=\(rangeLocation.map(String.init) ?? "")",
            "rangeLength=\(rangeLength.map(String.init) ?? "")",
            "containerUTF16Length=\(containerUTF16Length.map(String.init) ?? "")",
            "selectionBounds=\(rectSummary(selectionBoundsInScreen))",
            "popupAnchorRect=\(rectSummary(popupAnchorRectInScreen))",
        ]
        return lines.joined(separator: "\n")
    }

    var exportRecord: AccessibilityCaptureDiagnosticExportRecord {
        AccessibilityCaptureDiagnosticExportRecord(
            id: id,
            timestamp: timestamp,
            bundleID: bundleID,
            processID: processID,
            windowTitle: windowTitle,
            selectionCharacterCount: selectionCharacterCount,
            rangeLocation: rangeLocation,
            rangeLength: rangeLength,
            containerUTF16Length: containerUTF16Length,
            selectionBoundsInScreen: selectionBoundsInScreen.map(AccessibilityCaptureDiagnosticRect.init),
            popupAnchorRectInScreen: popupAnchorRectInScreen.map(AccessibilityCaptureDiagnosticRect.init),
            status: status.rawValue
        )
    }

    private func rectSummary(_ rect: CGRect?) -> String {
        guard let rect else { return "" }
        return "\(Int(rect.origin.x.rounded())),\(Int(rect.origin.y.rounded())),\(Int(rect.width.rounded())),\(Int(rect.height.rounded()))"
    }
}

struct AccessibilityCaptureDiagnosticRect: Codable, Equatable, Sendable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init(_ rect: CGRect) {
        self.x = rect.origin.x
        self.y = rect.origin.y
        self.width = rect.width
        self.height = rect.height
    }
}

struct AccessibilityCaptureDiagnosticExportRecord: Codable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let bundleID: String
    let processID: pid_t
    let windowTitle: String?
    let selectionCharacterCount: Int
    let rangeLocation: Int?
    let rangeLength: Int?
    let containerUTF16Length: Int?
    let selectionBoundsInScreen: AccessibilityCaptureDiagnosticRect?
    let popupAnchorRectInScreen: AccessibilityCaptureDiagnosticRect?
    let status: String
}

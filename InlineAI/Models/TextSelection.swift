import CoreGraphics
import Foundation

// @MX:NOTE: TextSelection holds captured text with source app context
// REQ-E-003: AC-E003-5 - includes rawText, sourceApp.bundleID, processID, windowTitle
struct TextSelectionRuntimeRange: Sendable, Equatable {
    let location: Int
    let length: Int
}

struct TextSelectionRuntimeContext: Sendable, Equatable {
    let utf16Range: TextSelectionRuntimeRange?
    let leadingContext: String
    let trailingContext: String
    let containerUTF16Length: Int?
    let boundsInScreen: CGRect?
    let popupAnchorRectInScreen: CGRect?

    init(
        utf16Range: TextSelectionRuntimeRange?,
        leadingContext: String,
        trailingContext: String,
        containerUTF16Length: Int?,
        boundsInScreen: CGRect? = nil,
        popupAnchorRectInScreen: CGRect? = nil
    ) {
        self.utf16Range = utf16Range
        self.leadingContext = leadingContext
        self.trailingContext = trailingContext
        self.containerUTF16Length = containerUTF16Length
        self.boundsInScreen = boundsInScreen
        self.popupAnchorRectInScreen = popupAnchorRectInScreen ?? boundsInScreen
    }

    var effectivePopupAnchorRect: CGRect? {
        popupAnchorRectInScreen ?? boundsInScreen
    }
}

struct TextSelection: Sendable {
    let rawText: String
    let sourceApp: AppContext
    let runtimeContext: TextSelectionRuntimeContext?

    init(
        rawText: String,
        sourceApp: AppContext,
        runtimeContext: TextSelectionRuntimeContext? = nil
    ) {
        self.rawText = rawText
        self.sourceApp = sourceApp
        self.runtimeContext = runtimeContext
    }

    var isEmpty: Bool {
        rawText.isEmpty
    }

    var characterCount: Int {
        rawText.count
    }

    // REQ-C-002: Warn for text over 10,000 characters
    var isLong: Bool {
        characterCount > 10_000
    }
}

import Foundation

// @MX:NOTE: HWP detection heuristics determine when to prefer direct HWPX editing

extension AppContext {
    /// Known Hancom/HWP bundle identifiers seen across Hancom Office variants.
    private static let knownHWPBundleIDs: Set<String> = [
        "com.hancom.hwp",
        "com.hancom.office.hwp",
        "com.hancom.office.hanword",
        "kr.co.hancom.hwp",
    ]

    /// Best-effort detection for Hancom HWP/HWPX editing context.
    var isLikelyHWPDocumentContext: Bool {
        let normalizedBundleID = bundleID.lowercased()
        if Self.knownHWPBundleIDs.contains(normalizedBundleID) {
            return true
        }

        if normalizedBundleID.contains("hancom"),
           (normalizedBundleID.contains("hwp") || normalizedBundleID.contains("hanword")) {
            return true
        }

        guard let windowTitle else { return false }
        let normalizedTitle = windowTitle.lowercased()
        return normalizedTitle.contains(".hwp") || normalizedTitle.contains(".hwpx")
    }
}

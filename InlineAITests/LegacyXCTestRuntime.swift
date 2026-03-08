import XCTest

@MainActor
protocol LegacyXCTestCase: AnyObject {
    init()
    func setUp() async throws
    func tearDown() async throws
}

extension XCTestCase: LegacyXCTestCase {}

@MainActor
func resetLegacyTestDefaults() {
    let defaults = UserDefaults.standard
    let keys = [
        "defaultTemplateId",
        "preferredLanguage",
        "streamingAnimationEnabled",
        "showInsertConfirmation",
        "autoCopyToClipboard",
        "hwpxDirectEditingEnabled",
        "hwpxMCPCommand",
        "hwpxMCPArguments",
        "hwpxMCPRequestTimeoutSeconds",
        "hwpxMCPDocumentPathHint",
        "hwpxMCPDocumentSearchRoots",
        "settingsWindowPosition",
    ]

    for key in keys {
        defaults.removeObject(forKey: key)
    }
}

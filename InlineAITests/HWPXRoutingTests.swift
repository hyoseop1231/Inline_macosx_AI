import XCTest
@testable import InlineAI

@MainActor
final class HWPXRoutingTests: XCTestCase {
    private let hwpxToggleKey = SettingsStorageKey.hwpxDirectEditingEnabled.rawValue

    func testFormatModeUsesHWPXDirectForHancomContextWhenEnabled() {
        let originalValue = UserDefaults.standard.object(forKey: hwpxToggleKey)
        defer { restore(originalValue, key: hwpxToggleKey) }
        UserDefaults.standard.set(true, forKey: hwpxToggleKey)

        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let context = AppContext(bundleID: "com.hancom.hwp", processID: 1, windowTitle: "문서.hwpx")

        XCTAssertEqual(viewModel.formatMode(for: context), .hwpxDirect)
    }

    func testFormatModeFallsBackToTextOnlyWhenToggleOff() {
        let originalValue = UserDefaults.standard.object(forKey: hwpxToggleKey)
        defer { restore(originalValue, key: hwpxToggleKey) }
        UserDefaults.standard.set(false, forKey: hwpxToggleKey)

        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let context = AppContext(bundleID: "com.hancom.hwp", processID: 1, windowTitle: "문서.hwpx")

        XCTAssertEqual(viewModel.formatMode(for: context), .textOnly)
    }

    func testFormatModeTextOnlyForNonHWPContext() {
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 2, windowTitle: "memo.txt")

        XCTAssertEqual(viewModel.formatMode(for: context), .textOnly)
    }

    private func restore(_ value: Any?, key: String) {
        if let value {
            UserDefaults.standard.set(value, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}

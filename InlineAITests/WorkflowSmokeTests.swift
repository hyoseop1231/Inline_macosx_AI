import XCTest
@testable import InlineAI

@MainActor
final class WorkflowSmokeTests: XCTestCase {
    func testDismissResetsPopupVisibilityAndStatus() {
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())

        viewModel.isVisible = true
        viewModel.accumulatedText = "partial"
        viewModel.appStatus = .processing

        viewModel.dismiss()

        XCTAssertFalse(viewModel.isVisible)
        XCTAssertTrue(viewModel.accumulatedText.isEmpty)
        XCTAssertEqual(viewModel.appStatus, .idle)
        if case .idle = viewModel.state {
            XCTAssertTrue(true)
        } else {
            XCTFail("Popup state should return to idle after dismiss")
        }
    }

    func testConnectionTestUsesInjectedTesterResult() async {
        let keychain = MockKeychainServicing()
        try? await keychain.saveAPIKey("sk-ant-api03-valid-key-12345678901234567890")

        let viewModel = SettingsViewModel(
            keychainService: keychain,
            connectionTester: { _ in .failure("smoke failure") }
        )

        let result = await viewModel.testConnection()

        XCTAssertFalse(result.isSuccess)
        XCTAssertEqual(result.message, "smoke failure")
        XCTAssertEqual(viewModel.connectionTestResult, .failure("smoke failure"))
        XCTAssertFalse(viewModel.isTestingConnection)
    }

    func testRequestTemplateAdaptsToPreferredLanguageSetting() {
        let preferredLanguageKey = SettingsStorageKey.preferredLanguage.rawValue
        let originalValue = UserDefaults.standard.object(forKey: preferredLanguageKey)
        defer {
            if let originalValue {
                UserDefaults.standard.set(originalValue, forKey: preferredLanguageKey)
            } else {
                UserDefaults.standard.removeObject(forKey: preferredLanguageKey)
            }
        }

        UserDefaults.standard.set("ko", forKey: preferredLanguageKey)
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let requestTemplate = viewModel.requestTemplate(from: .translateEnToKo)

        guard case .custom(let prompt) = requestTemplate else {
            XCTFail("Expected translation template to become dynamic custom prompt")
            return
        }
        XCTAssertTrue(prompt.contains("Korean"))
    }

    func testPopupAnchorRectUsesRuntimePopupAnchorWhenAvailable() {
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let selection = TextSelection(
            rawText: "선택 문장",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 101, windowTitle: "sample.hwpx"),
            runtimeContext: TextSelectionRuntimeContext(
                utf16Range: TextSelectionRuntimeRange(location: 10, length: 4),
                leadingContext: "앞",
                trailingContext: "뒤",
                containerUTF16Length: 40,
                boundsInScreen: CGRect(x: 100, y: 200, width: 120, height: 20),
                popupAnchorRectInScreen: CGRect(x: 208, y: 200, width: 12, height: 20)
            )
        )

        viewModel.state = .ready(selection)
        viewModel.prepareCapturedSelection(selection)

        XCTAssertEqual(viewModel.popupAnchorRect, CGRect(x: 208, y: 200, width: 12, height: 20))
    }
}

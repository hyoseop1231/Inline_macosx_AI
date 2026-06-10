import Foundation
import OSLog

// @MX:ANCHOR: AppEnvironment is the root dependency injection container
// @MX:REASON: All services are created and owned here; 5+ consumers depend on this container
// @MX:SPEC: SPEC-INLINE-001

/// Root dependency injection container
/// Provides lazy initialization of all services
@MainActor
final class AppEnvironment {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "AppEnvironment")

    // MARK: - Services

    let hotKeyManager: HotKeyManager
    let accessibilityService: any TextCapturing
    let clipboardCaptureService: any TextCapturing
    let keychainService: any KeychainServicing
    let textInjectionService: any TextInjecting
    let clipboardInjectionService: any TextInjecting
    let hwpxMCPBridgeService: any HWPXDirectEditing
    let documentImportService: any ReferenceDocumentImporting
    let referenceRankingService: any ReferenceRanking
    let popupResultExportService: any PopupResultExporting

    // MARK: - New Services (SPEC-INLINE-002)

    /// User preferences manager
    /// @MX:NOTE: Uses @AppStorage internally for non-secret preferences
    var userPreferences = UserPreferences()

    /// Transformation history service
    /// Registered lazily; will be created in Task #3
    private var _historyService: (any TransformationHistoryProviding)?
    private var _referenceVaultService: (any ReferenceVaultProviding)?
    private var _pendingReferenceHandoffService: (any PendingReferenceHandoffProviding)?
    private var _structuredEditAuditService: (any StructuredEditAuditProviding)?
    private var _accessibilityCaptureDiagnosticsService: (any AccessibilityCaptureDiagnosticsProviding)?

    /// Get or create the transformation history service
    func historyService() -> any TransformationHistoryProviding {
        if let existing = _historyService { return existing }
        let service = TransformationHistoryService()
        _historyService = service
        return service
    }

    func referenceVaultService() -> any ReferenceVaultProviding {
        if let existing = _referenceVaultService { return existing }
        let service = ReferenceVaultService()
        _referenceVaultService = service
        return service
    }

    func pendingReferenceHandoffService() -> any PendingReferenceHandoffProviding {
        if let existing = _pendingReferenceHandoffService { return existing }
        let service = PendingReferenceHandoffService()
        _pendingReferenceHandoffService = service
        return service
    }

    func structuredEditAuditService() -> any StructuredEditAuditProviding {
        if let existing = _structuredEditAuditService { return existing }
        let service = StructuredEditAuditService()
        _structuredEditAuditService = service
        return service
    }

    func accessibilityCaptureDiagnosticsService() -> any AccessibilityCaptureDiagnosticsProviding {
        if let existing = _accessibilityCaptureDiagnosticsService { return existing }
        let service = AccessibilityCaptureDiagnosticsService()
        _accessibilityCaptureDiagnosticsService = service
        return service
    }

    // Claude API client initialized lazily when API key is available
    private var _claudeAPIClient: (any AITransforming)?
    private var _cachedAPIKey: String?
    private let claudeClientFactory: @Sendable (String) -> any AITransforming

    func claudeAPIClient() async -> (any AITransforming)? {
        let storedKey = ((try? await keychainService.retrieveAPIKey()) ?? nil) ?? ""
        let baseOverride = UserDefaults.standard
            .string(forKey: ClaudeAPIClient.baseURLDefaultsKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        // 로컬/사내 프록시(base URL override)가 설정돼 있으면 API 키 없이도 동작한다.
        let apiKey: String
        if storedKey.isEmpty {
            guard !baseOverride.isEmpty, baseOverride != ClaudeAPIClient.defaultBaseURL else {
                Self.logger.warning("No API key found in Keychain")
                return nil
            }
            apiKey = ""
        } else {
            apiKey = storedKey
        }

        // base URL 이 바뀌어도 캐시가 무효화되도록 캐시 키에 포함
        let cacheKey = apiKey + "|" + baseOverride
        if let existing = _claudeAPIClient, _cachedAPIKey == cacheKey {
            return existing
        }

        let client = claudeClientFactory(apiKey)
        _claudeAPIClient = client
        _cachedAPIKey = cacheKey
        return client
    }

    /// Invalidates the cached Claude API client (e.g., when API key changes)
    func invalidateAPIClient() {
        _claudeAPIClient = nil
        _cachedAPIKey = nil
    }

    /// Graceful service shutdown during app termination.
    func shutdown() async {
        await hwpxMCPBridgeService.shutdown()
    }

    // MARK: - HWP Bridge Factory

    /// 기본 HWP 브리지 선택. Router 경로(기본) → `.hwp`/`.hwpx` 포맷별 분기.
    /// `hwpBridgeUseRouter=false` 로 롤백 시 기존 `HWPXMCPBridgeService` 단독 사용.
    /// @MX:NOTE: Stage 4 (RHWP_INTEGRATION_PLAN.md) feature flag — 런타임 회귀 방어용
    static nonisolated func makeDefaultHwpBridge() -> any HWPXDirectEditing {
        let useRouter = (UserDefaults.standard.object(forKey: "hwpBridgeUseRouter") as? Bool) ?? true
        if useRouter {
            return HwpBridgeRouter()
        }
        return HWPXMCPBridgeService()
    }

    // MARK: - Initialization

    init(
        hotKeyManager: HotKeyManager = HotKeyManager(),
        accessibilityService: (any TextCapturing)? = nil,
        clipboardCaptureService: any TextCapturing = ClipboardCaptureService(),
        keychainService: any KeychainServicing = KeychainService(),
        textInjectionService: any TextInjecting = TextInjectionService(),
        clipboardInjectionService: any TextInjecting = ClipboardInjectionService(),
        hwpxMCPBridgeService: any HWPXDirectEditing = AppEnvironment.makeDefaultHwpBridge(),
        documentImportService: any ReferenceDocumentImporting = DocumentImportService(),
        referenceRankingService: any ReferenceRanking = ReferenceRankingService(),
        popupResultExportService: any PopupResultExporting = PopupResultExportService(),
        historyService: (any TransformationHistoryProviding)? = nil,
        referenceVaultService: (any ReferenceVaultProviding)? = nil,
        pendingReferenceHandoffService: (any PendingReferenceHandoffProviding)? = nil,
        structuredEditAuditService: (any StructuredEditAuditProviding)? = nil,
        accessibilityCaptureDiagnosticsService: (any AccessibilityCaptureDiagnosticsProviding)? = nil,
        claudeClientFactory: @escaping @Sendable (String) -> any AITransforming = { ClaudeAPIClient(apiKey: $0) }
    ) {
        let resolvedAccessibilityDiagnosticsService =
            accessibilityCaptureDiagnosticsService ?? AccessibilityCaptureDiagnosticsService.shared

        self._accessibilityCaptureDiagnosticsService = resolvedAccessibilityDiagnosticsService
        self.hotKeyManager = hotKeyManager
        self.accessibilityService = accessibilityService
            ?? AccessibilityService(diagnosticsRecorder: resolvedAccessibilityDiagnosticsService)
        self.clipboardCaptureService = clipboardCaptureService
        self.keychainService = keychainService
        self.textInjectionService = textInjectionService
        self.clipboardInjectionService = clipboardInjectionService
        self.hwpxMCPBridgeService = hwpxMCPBridgeService
        self.documentImportService = documentImportService
        self.referenceRankingService = referenceRankingService
        self.popupResultExportService = popupResultExportService
        self._historyService = historyService
        self._referenceVaultService = referenceVaultService
        self._pendingReferenceHandoffService = pendingReferenceHandoffService
        self._structuredEditAuditService = structuredEditAuditService
        self.claudeClientFactory = claudeClientFactory
        Self.logger.info("AppEnvironment initialized")
    }
}

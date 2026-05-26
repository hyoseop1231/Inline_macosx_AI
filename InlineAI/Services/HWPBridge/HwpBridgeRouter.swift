@preconcurrency import Foundation
import OSLog

// @MX:NOTE: HwpBridgeRouter is a single HWPXDirectEditing facade that dispatches each call to either
// RhwpMcpBridgeService (.hwp / .hwpx 읽기 / 양식 필드) or HWPXMCPBridgeService (.hwpx 쓰기, 폴백).
// @MX:REASON: rhwp v0.7.3 (issue #196) still blocks .hwpx re-save; hwpx-mcp remains the only .hwpx writer.
// Stage 3 of RHWP_INTEGRATION_PLAN.md. Backward-compatible: defaults can restore hwpx-only behaviour via UserDefaults.

enum RoutingDecision: String, Sendable, Equatable {
    case rhwp
    case hwpx
}

struct HwpBridgeRouterConfig: Sendable, Equatable {
    /// rhwp 브리지를 전역적으로 사용할지 여부. false 면 모든 호출이 hwpx 로 간다 (feature-flag off).
    let rhwpEnabled: Bool
    /// .hwpx 쓰기 조차 rhwp 로 시도할지. rhwp #196 해결 시까지 false 권장.
    let allowRhwpForHwpxWrite: Bool
    /// 포맷 미상일 때 기본적으로 rhwp 를 선호할지. false 면 hwpx (기존 동작 보존).
    let preferRhwpWhenUnknown: Bool

    static let defaults = HwpBridgeRouterConfig(
        rhwpEnabled: true,
        allowRhwpForHwpxWrite: false,
        preferRhwpWhenUnknown: false
    )

    /// UserDefaults 에서 로드. 값이 없으면 `.defaults` 사용.
    static func loadFromUserDefaults(_ defaults: UserDefaults = .standard) -> HwpBridgeRouterConfig {
        let enabled = (defaults.object(forKey: Key.rhwpEnabled) as? Bool) ?? HwpBridgeRouterConfig.defaults.rhwpEnabled
        let allowHwpxWrite = (defaults.object(forKey: Key.allowRhwpForHwpxWrite) as? Bool)
            ?? HwpBridgeRouterConfig.defaults.allowRhwpForHwpxWrite
        let preferUnknown = (defaults.object(forKey: Key.preferRhwpWhenUnknown) as? Bool)
            ?? HwpBridgeRouterConfig.defaults.preferRhwpWhenUnknown
        return HwpBridgeRouterConfig(
            rhwpEnabled: enabled,
            allowRhwpForHwpxWrite: allowHwpxWrite,
            preferRhwpWhenUnknown: preferUnknown
        )
    }

    enum Key {
        static let rhwpEnabled = "rhwpBridgeEnabled"
        static let allowRhwpForHwpxWrite = "rhwpAllowHwpxWrite"
        static let preferRhwpWhenUnknown = "rhwpPreferWhenUnknown"
    }
}

actor HwpBridgeRouter: HWPXDirectEditing {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "HwpBridgeRouter")

    private let rhwp: RhwpMcpBridgeService
    private let hwpx: HWPXMCPBridgeService
    private var lastUsedBridge: RoutingDecision = .hwpx
    private var lastRoutingReason: String?

    init(
        rhwp: RhwpMcpBridgeService = RhwpMcpBridgeService(),
        hwpx: HWPXMCPBridgeService = HWPXMCPBridgeService()
    ) {
        self.rhwp = rhwp
        self.hwpx = hwpx
    }

    // MARK: - HWPXDirectEditing

    func replaceSelection(originalText: String, with transformedText: String, context: AppContext) async -> Bool {
        let decision = routeForWrite(context: context)
        note(decision: decision, intent: "replaceSelection", context: context)
        switch decision {
        case .rhwp:
            return await rhwp.replaceSelection(originalText: originalText, with: transformedText, context: context)
        case .hwpx:
            return await hwpx.replaceSelection(originalText: originalText, with: transformedText, context: context)
        }
    }

    func applyEdit(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference,
        text: String?,
        context: AppContext
    ) async -> Bool {
        let decision = routeForWrite(context: context)
        note(decision: decision, intent: "applyEdit.\(intent.rawValue)", context: context)
        switch decision {
        case .rhwp:
            return await rhwp.applyEdit(intent: intent, reference: reference, text: text, context: context)
        case .hwpx:
            return await hwpx.applyEdit(intent: intent, reference: reference, text: text, context: context)
        }
    }

    func undoLastEdit() async -> Bool {
        // Undo 는 상태가 각 브리지에 있으므로 마지막으로 사용된 브리지에 위임한다.
        Self.logger.debug("undo 위임 대상: \(self.lastUsedBridge.rawValue, privacy: .public)")
        switch lastUsedBridge {
        case .rhwp:
            return await rhwp.undoLastEdit()
        case .hwpx:
            return await hwpx.undoLastEdit()
        }
    }

    func scanDocument(context: AppContext, options: HWPDocumentScanOptions) async -> HWPDocumentSnapshot? {
        let decision = routeForRead(context: context)
        note(decision: decision, intent: "scanDocument", context: context)
        switch decision {
        case .rhwp:
            return await rhwp.scanDocument(context: context, options: options)
        case .hwpx:
            return await hwpx.scanDocument(context: context, options: options)
        }
    }

    func shutdown() async {
        await rhwp.shutdown()
        await hwpx.shutdown()
    }

    func lastFailureMessage() async -> String? {
        // 실패 메시지 전용. 라우팅 이유는 `debugLastDecision()` 으로만 노출.
        switch lastUsedBridge {
        case .rhwp: return await rhwp.lastFailureMessage()
        case .hwpx: return await hwpx.lastFailureMessage()
        }
    }

    // MARK: - Introspection (후속 테스트·Stage 5 Settings UI 용)

    enum RouteMode: Sendable {
        case read
        case write
    }

    func debugLastDecision() -> (bridge: RoutingDecision, reason: String?) {
        (lastUsedBridge, lastRoutingReason)
    }

    /// Dry-run 라우팅 결정. process 기동·파일 I/O 없이 순수 결정 로직만 실행.
    /// Stage 7 table-driven 테스트용.
    func debugRoute(context: AppContext, mode: RouteMode) -> RoutingDecision {
        switch mode {
        case .read: return routeForRead(context: context)
        case .write: return routeForWrite(context: context)
        }
    }

    // MARK: - Routing

    private func routeForWrite(context: AppContext) -> RoutingDecision {
        let config = HwpBridgeRouterConfig.loadFromUserDefaults()
        guard config.rhwpEnabled else {
            lastRoutingReason = "rhwpEnabled=false → hwpx (feature flag off)"
            return .hwpx
        }

        switch detectFormat(from: context) {
        case .hwp:
            lastRoutingReason = "write .hwp → rhwp"
            return .rhwp
        case .hwpx:
            if config.allowRhwpForHwpxWrite {
                lastRoutingReason = "write .hwpx + allowRhwpForHwpxWrite=true → rhwp (실험)"
                return .rhwp
            }
            lastRoutingReason = "write .hwpx → hwpx (rhwp #196 저장 차단)"
            return .hwpx
        case .unknown:
            if config.preferRhwpWhenUnknown {
                lastRoutingReason = "write format=unknown, preferRhwpWhenUnknown=true → rhwp"
                return .rhwp
            }
            lastRoutingReason = "write format=unknown → hwpx (기본 폴백)"
            return .hwpx
        }
    }

    private func routeForRead(context: AppContext) -> RoutingDecision {
        let config = HwpBridgeRouterConfig.loadFromUserDefaults()
        guard config.rhwpEnabled else {
            lastRoutingReason = "rhwpEnabled=false → hwpx (feature flag off)"
            return .hwpx
        }

        switch detectFormat(from: context) {
        case .hwp:
            lastRoutingReason = "read .hwp → rhwp"
            return .rhwp
        case .hwpx:
            // 읽기는 rhwp 가 정확도 우위. rhwp #196 은 저장만 제한하므로 읽기는 자유.
            lastRoutingReason = "read .hwpx → rhwp (읽기 허용)"
            return .rhwp
        case .unknown:
            if config.preferRhwpWhenUnknown {
                lastRoutingReason = "read format=unknown, preferRhwpWhenUnknown=true → rhwp"
                return .rhwp
            }
            lastRoutingReason = "read format=unknown → hwpx (기본 폴백)"
            return .hwpx
        }
    }

    private func detectFormat(from context: AppContext) -> DocumentFormat {
        let title = (context.windowTitle ?? "").lowercased()
        // .hwpx 가 .hwp 의 상위 접두사를 포함하므로 먼저 체크한다.
        if title.contains(".hwpx") { return .hwpx }
        if title.contains(".hwp") { return .hwp }
        return .unknown
    }

    private func note(decision: RoutingDecision, intent: String, context: AppContext) {
        lastUsedBridge = decision
        let reason = lastRoutingReason ?? "-"
        Self.logger.info("[router] \(intent, privacy: .public) → \(decision.rawValue, privacy: .public) (\(reason, privacy: .public))")
    }

    private enum DocumentFormat: Sendable {
        case hwp
        case hwpx
        case unknown
    }
}

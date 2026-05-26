import AppKit
import CryptoKit
import Foundation
import OSLog

// @MX:NOTE: RhwpSmokeRunner is a headless smoke harness for Stage 3+4 RHWP integration.
// It is entered via `./scripts/swiftpm.sh run -- --rhwp-smoke <path>` and exits
// after one Router→Bridge→rhwp-mcp roundtrip. No GUI, no status bar, no hotkey.
// @MX:REASON: GUI 풀 E2E 대신 Swift 계층에서 재현 가능한 자동 검증 제공.
// @MX:TODO: 후속 세션에서 Package.swift 에 별도 executableTarget 으로 분리 후 이 파일은 삭제 검토.

enum RhwpSmokeRunner {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "RhwpSmokeRunner")
    private static let flag = "--rhwp-smoke"
    private static let hintKey = "rhwpMCPDocumentPathHint"

    /// CLI 인자에 `--rhwp-smoke` 가 있으면 true.
    static func shouldRun() -> Bool {
        CommandLine.arguments.contains(flag)
    }

    /// `--rhwp-smoke <path>` 형식에서 path 부분을 꺼낸다. 실패 시 nil.
    private static func targetPath() -> String? {
        let args = CommandLine.arguments
        guard let idx = args.firstIndex(of: flag) else { return nil }
        let next = args.index(after: idx)
        guard next < args.endIndex else { return nil }
        let candidate = args[next]
        return candidate.hasPrefix("--") ? nil : candidate
    }

    /// AppDelegate 에서 호출. 실제 Router → Bridge → rhwp-mcp 왕복을 수행하고 결과를 stdout 으로 출력한다.
    static func run(environment: AppEnvironment) async -> Int32 {
        print("[rhwp-smoke] start")
        Self.logger.info("rhwp-smoke start")

        guard let path = targetPath() else {
            print("[rhwp-smoke] FAIL usage: \(flag) <absolute/path.hwp>")
            return 2
        }
        guard FileManager.default.fileExists(atPath: path) else {
            print("[rhwp-smoke] FAIL file not found: \(path)")
            return 2
        }

        print("[rhwp-smoke] target=\(path)")

        // UserDefaults hint 로 경로 해석을 결정적으로. windowTitle 에 path 를 넣어 Router 의 라우팅도 고정.
        UserDefaults.standard.set(path, forKey: hintKey)
        defer { UserDefaults.standard.removeObject(forKey: hintKey) }

        let sha0 = fileSHA256(path) ?? "?"
        let size0 = fileSize(path) ?? -1
        print("[rhwp-smoke] before sha=\(sha0) size=\(size0)")

        let bridge = environment.hwpxMCPBridgeService
        let bridgeType = String(describing: type(of: bridge))
        print("[rhwp-smoke] bridge type=\(bridgeType)")
        if bridge is HwpBridgeRouter {
            print("[rhwp-smoke] router=HwpBridgeRouter (Stage 4 default injection OK)")
        } else {
            print("[rhwp-smoke] note: bridge is not HwpBridgeRouter. hwpBridgeUseRouter=false 상태일 수 있음.")
        }

        let context = AppContext(
            bundleID: "com.hnc.hwp",
            processID: 0,
            windowTitle: path
        )

        // 1) scanDocument — Router 가 .hwp 를 감지해 rhwp 로 라우팅 + 블록 리스트 획득
        let snapshot = await bridge.scanDocument(context: context, options: .default)
        guard let snap = snapshot else {
            let msg = await bridge.lastFailureMessage() ?? "-"
            print("[rhwp-smoke] FAIL scanDocument returned nil lastFailure=\(msg)")
            await bridge.shutdown()
            return 3
        }
        print("[rhwp-smoke] scan blocks=\(snap.blocks.count) title=\(snap.documentTitle)")

        guard let firstBlock = snap.blocks.first(where: { block in
            !block.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }) else {
            print("[rhwp-smoke] FAIL snapshot has no non-empty block")
            await bridge.shutdown()
            return 3
        }
        print("[rhwp-smoke] first-block text=\(firstBlock.text.prefix(40))")

        // 첫 non-empty block 에서 길이 2~12자 단어 선택
        let words = firstBlock.text
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { (2...12).contains($0.count) }
        guard let find = words.first else {
            print("[rhwp-smoke] FAIL no suitable target word")
            await bridge.shutdown()
            return 3
        }
        let replace = "\(find)[SMOKE]"
        print("[rhwp-smoke] replace '\(find)' → '\(replace)'")

        // 2) replaceSelection — Router 경유 → rhwp 위임 → rhwp_replace_text(all:forcedTrue) → save
        let ok = await bridge.replaceSelection(originalText: find, with: replace, context: context)
        let msg = await bridge.lastFailureMessage() ?? "-"
        print("[rhwp-smoke] replaceSelection ok=\(ok) lastFailure=\(msg)")

        let sha1 = fileSHA256(path) ?? "?"
        let size1 = fileSize(path) ?? -1
        print("[rhwp-smoke] after  sha=\(sha1) size=\(size1)")

        // CFB magic bytes 검증 (HWP5 유효성)
        let magicOK = verifyCfbMagic(path)
        print("[rhwp-smoke] cfb-magic=\(magicOK ? "OK" : "MISSING")")

        await bridge.shutdown()

        let changed = sha0 != sha1
        let verdict = ok && changed && magicOK
        print("[rhwp-smoke] VERDICT \(verdict ? "PASS" : "FAIL") (ok=\(ok) changed=\(changed) magic=\(magicOK))")
        return verdict ? 0 : 1
    }

    // MARK: - File helpers

    private static func fileSHA256(_ path: String) -> String? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func fileSize(_ path: String) -> Int64? {
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        return (attrs?[.size] as? NSNumber)?.int64Value
    }

    private static func verifyCfbMagic(_ path: String) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: URL(fileURLWithPath: path)) else { return false }
        defer { try? handle.close() }
        let head = try? handle.read(upToCount: 8)
        let magic = Data([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])
        return head == magic
    }
}

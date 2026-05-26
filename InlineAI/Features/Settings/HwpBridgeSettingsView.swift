import SwiftUI

// @MX:NOTE: HwpBridgeSettingsView — Stage 5 UI for RHWP integration (RHWP_INTEGRATION_PLAN.md)
// @MX:REASON: rhwp vs hwpx 브리지 라우팅을 사용자가 직접 제어하도록 노출 (feature flag 체인의 사용자 진입점)

/// HWP 브리지(rhwp / hwpx) 라우팅 및 실험 옵션 설정 탭
struct HwpBridgeSettingsView: View {
    @AppStorage(SettingsStorageKey.hwpBridgeUseRouter.rawValue) private var useRouter: Bool = true
    @AppStorage(SettingsStorageKey.rhwpBridgeEnabled.rawValue) private var rhwpEnabled: Bool = true
    @AppStorage(SettingsStorageKey.rhwpAllowHwpxWrite.rawValue) private var allowHwpxWrite: Bool = false

    var body: some View {
        Form {
            Section("HWP 브리지 라우팅") {
                Toggle("라우터 사용 (.hwp / .hwpx 자동 선택)", isOn: $useRouter)
                Text("끄면 레거시 hwpx 브리지만 사용합니다 (긴급 롤백).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("rhwp 엔진 (.hwp 편집)") {
                Toggle("rhwp 엔진 활성화", isOn: $rhwpEnabled)
                    .disabled(!useRouter)
                Text(".hwp 편집·저장에 Rust/WASM rhwp 엔진을 사용합니다. 끄면 모든 호출이 hwpx 에 위임됩니다.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("실험 — .hwpx 쓰기 (위험)") {
                Toggle("rhwp 로 .hwpx 쓰기 시도", isOn: $allowHwpxWrite)
                    .disabled(!(useRouter && rhwpEnabled))
                Text("rhwp v0.7.3 은 .hwpx 저장이 차단되어 있습니다 (rhwp issue #196). 켜면 실험적으로 rhwp 로 저장을 시도하지만 현재는 실패가 예상됩니다.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Section("변경 적용 시점") {
                Text("설정은 다음 앱 기동부터 반영됩니다. 즉시 롤백이 필요하면 터미널에서:")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("defaults write com.hyoseopkim.inline-ai hwpBridgeUseRouter -bool NO")
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    HwpBridgeSettingsView()
        .frame(width: 500, height: 400)
}
#endif

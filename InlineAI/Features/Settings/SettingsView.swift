import AppKit
import SwiftUI

// @MX:NOTE: SettingsView is the root SwiftUI view for Settings window
// REQ-E-001: AC-E001-3 - Tabs for API Key, Hotkey, Templates, Language

/// Root Settings view with tabbed navigation
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        TabView {
            APIKeySettingsView(viewModel: viewModel)
                .tabItem {
                    Label("API Key", systemImage: "key")
                }

            HotkeySettingsView(viewModel: viewModel)
                .tabItem {
                    Label("Hotkey", systemImage: "keyboard")
                }

            PromptTemplateSettingsView(viewModel: viewModel)
                .tabItem {
                    Label("Templates", systemImage: "doc.text")
                }

            LanguageSettingsView(viewModel: viewModel)
                .tabItem {
                    Label("Language", systemImage: "globe")
                }

            DiagnosticsSettingsView(viewModel: viewModel)
                .tabItem {
                    Label("Diagnostics", systemImage: "stethoscope")
                }

            HwpBridgeSettingsView()
                .tabItem {
                    Label("HWP Bridge", systemImage: "doc.richtext")
                }
        }
        .frame(minWidth: 520, minHeight: 420)
        .padding()
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    SettingsView(viewModel: SettingsViewModel())
        .frame(width: 500, height: 400)
}
#endif

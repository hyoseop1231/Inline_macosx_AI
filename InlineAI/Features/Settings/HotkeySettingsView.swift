import AppKit
import SwiftUI
import KeyboardShortcuts

// @MX:NOTE: HotkeySettingsView uses KeyboardShortcuts.Recorder for hotkey customization
// REQ-E-003: Hotkey recorder with reset to default

/// Hotkey settings view with recorder and reset button
struct HotkeySettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    // Current hotkey display
                    HStack {
                        Text("Current Hotkey:")
                            .fontWeight(.medium)

                        Spacer()

                        // Display current shortcut
                        if let shortcut = KeyboardShortcuts.getShortcut(for: .inlineAIActivation) {
                            Text(shortcut.description)
                                .font(.system(.body, design: .monospaced))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.secondary.opacity(0.1))
                                .cornerRadius(4)
                        } else {
                            Text("Not set")
                                .foregroundColor(.secondary)
                        }
                    }

                    Divider()

                    // Recorder for new hotkey
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Record New Hotkey:")
                            .fontWeight(.medium)

                        KeyboardShortcuts.Recorder(for: .inlineAIActivation) { _ in
                            // Shortcut changed callback
                            // The KeyboardShortcuts package handles persistence automatically
                        }
                        .accessibilityIdentifier("hotkeyRecorder")
                    }

                    Divider()

                    // Reset button
                    HStack {
                        Button("Reset to Default (Cmd+Shift+I)") {
                            viewModel.resetHotkeyToDefault()
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("resetHotkeyButton")

                        Spacer()
                    }
                }
            } header: {
                Text("Global Hotkey")
                    .font(.headline)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Press the global hotkey to activate Inline AI popup.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("The hotkey works system-wide, even when other apps are active.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    HotkeySettingsView(viewModel: SettingsViewModel())
        .frame(width: 450, height: 300)
}
#endif

import AppKit
import SwiftUI

struct DiagnosticsSettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @State private var logFilePath: String = ""

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .medium
        return formatter
    }()

    var body: some View {
        Form {
            Section {
                Toggle("Enable runtime accessibility diagnostics", isOn: $viewModel.accessibilityDiagnosticsEnabled)
                    .accessibilityIdentifier("accessibilityDiagnosticsEnabledToggle")

                Text("When enabled, selection range and geometry metadata are captured for live Hancom runtime debugging. User text is never recorded.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("Runtime Capture")
                    .font(.headline)
            }

            Section {
                HStack {
                    Button("Refresh") {
                        Task {
                            await reloadDiagnostics()
                        }
                    }

                    Button("Copy Recent") {
                        Task {
                            await viewModel.copyAccessibilityDiagnostics()
                        }
                    }

                    Button("Export JSONL") {
                        Task {
                            await viewModel.exportAccessibilityDiagnostics()
                        }
                    }

                    Button("Clear") {
                        Task {
                            await viewModel.clearAccessibilityDiagnostics()
                            await reloadDiagnostics()
                        }
                    }
                    .foregroundStyle(.red)
                }

                if let message = viewModel.accessibilityDiagnosticsStatusMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Session log file")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text(logFilePath.isEmpty ? "Loading..." : logFilePath)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
            } header: {
                Text("Export")
                    .font(.headline)
            }

            Section {
                if viewModel.recentAccessibilityDiagnostics.isEmpty {
                    Text("No captured diagnostics yet")
                        .foregroundColor(.secondary)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(viewModel.recentAccessibilityDiagnostics) { diagnostic in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(diagnostic.menuTitle)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Text(Self.timestampFormatter.string(from: diagnostic.timestamp))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(diagnostic.clipboardSummary)
                                        .font(.system(.caption, design: .monospaced))
                                        .textSelection(.enabled)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(Color.secondary.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .frame(minHeight: 220)
                }
            } header: {
                Text("Recent Diagnostics")
                    .font(.headline)
            }
        }
        .formStyle(.grouped)
        .task {
            await reloadDiagnostics()
        }
    }

    private func reloadDiagnostics() async {
        await viewModel.refreshAccessibilityDiagnostics()
        logFilePath = await viewModel.accessibilityDiagnosticsLogPath()
    }
}

#if canImport(PreviewsMacros)
#Preview {
    DiagnosticsSettingsView(viewModel: SettingsViewModel())
        .frame(width: 560, height: 480)
}
#endif

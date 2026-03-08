import AppKit
import SwiftUI

// @MX:NOTE: SettingsWindow is a standard NSWindow for persistent configuration UI
// REQ-E-001: AC-E001-2 - NSWindow (not NSPanel) with standard chrome

/// Settings window for application configuration
/// Uses NSWindow (not NSPanel) because Settings is persistent configuration UI
/// that should appear in Window menu and be independently manageable
final class SettingsWindow: NSWindow {

    // MARK: - Constants

    private enum Constants {
        static let defaultWidth: CGFloat = 620
        static let defaultHeight: CGFloat = 520
        static let minWidth: CGFloat = 520
        static let minHeight: CGFloat = 420
    }

    // MARK: - Initialization

    init(viewModel: SettingsViewModel) {
        // Create with standard window style
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Constants.defaultWidth, height: Constants.defaultHeight),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )

        configureWindow()
        setupContentView(with: viewModel)
    }

    // MARK: - Configuration

    private func configureWindow() {
        // Set window properties
        title = "Settings"
        minSize = NSSize(width: Constants.minWidth, height: Constants.minHeight)

        // Center on screen
        center()

        // Set window level to normal (not floating)
        // REQ-S-004: AC-S004-2 - Settings at .normal level, popup at .floating
        level = .normal

        // Allow window to be key
        acceptsMouseMovedEvents = true
        isMovableByWindowBackground = true

        // Set frame autosave for position memory
        // REQ-O-001: AC-O001-1 - remember window position
        setFrameAutosaveName("SettingsWindow")
    }

    private func setupContentView(with viewModel: SettingsViewModel) {
        // Create SwiftUI view with viewModel
        let settingsView = SettingsView(viewModel: viewModel)

        // Create hosting view
        let hostingView = NSHostingView(rootView: settingsView)
        hostingView.translatesAutoresizingMaskIntoConstraints = true
        hostingView.autoresizingMask = [.width, .height]

        // Set as content view
        contentView = hostingView
    }

    // MARK: - Window Lifecycle

    override func close() {
        // Save window position before closing
        // REQ-O-001: AC-O001-1
        super.close()
    }
}

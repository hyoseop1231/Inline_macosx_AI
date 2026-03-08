import AppKit
import SwiftUI

// @MX:NOTE: SettingsWindowController ensures singleton pattern for Settings window
// REQ-E-001: AC-E001-4 - Only one Settings window instance at a time

/// Singleton window controller for Settings window
/// Ensures only one Settings window exists at any time
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {

    // MARK: - Singleton

    /// Shared singleton instance
    static let shared = SettingsWindowController()

    // MARK: - Properties

    private var viewModel: SettingsViewModel?

    // MARK: - Initialization

    private init() {
        // Create viewModel
        let viewModel = SettingsViewModel()
        self.viewModel = viewModel

        // Create window
        let window = SettingsWindow(viewModel: viewModel)

        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public Methods

    /// Shows the Settings window, bringing it to front
    /// REQ-E-001: AC-E001-1 - Opens Settings window from menu bar
    func showSettings() {
        guard let window = window else { return }

        // Restore saved position if available
        if let savedPosition = viewModel?.loadWindowPosition() {
            window.setFrameOrigin(savedPosition)
        } else {
            window.center()
        }

        // Make key and front
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    /// Closes the Settings window
    func closeSettings() {
        // Save position before closing
        if let window = window {
            viewModel?.saveWindowPosition(window.frame.origin)
        }
        close()
    }

    // MARK: - Window Lifecycle

    func windowWillClose(_ notification: Notification) {
        // Save window position on close
        if let window = window {
            viewModel?.saveWindowPosition(window.frame.origin)
        }
    }
}

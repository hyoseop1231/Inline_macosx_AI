import AppKit
import SwiftUI
import OSLog
import Dispatch

// @MX:NOTE: AppDelegate manages NSStatusItem, hotkey registration, and popup lifecycle
// REQ-U-001: AC-001-1, AC-001-2, AC-001-3 - menu bar icon with dropdown menu
// REQ-E-013: Menu bar history submenu
// REQ-E-014: Quick prompt template shortcuts
// REQ-S-001: Dynamic status indicator
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "AppDelegate")

    var statusItem: NSStatusItem?
    private(set) var popupWindow: InlinePopupWindow?
    private var referenceLibraryWindowController: ReferenceLibraryWindowController?

    let environment: AppEnvironment
    private(set) lazy var viewModel = InlinePopupViewModel(environment: environment)

    /// Pre-selected template for next popup invocation
    /// REQ-E-014: AC-E014-2 - pre-select template before next hotkey
    private var preSelectedTemplate: PromptTemplate = .rewrite
    private var popupUsesManualSize = false
    private var isAutosizingPopup = false

    override init() {
        self.environment = AppEnvironment()
        super.init()
    }

    init(environment: AppEnvironment) {
        self.environment = environment
        super.init()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // @MX:NOTE: Stage 4 headless smoke — --rhwp-smoke <path> 로 기동하면 Router 검증 후 종료
        if RhwpSmokeRunner.shouldRun() {
            Task { @MainActor in
                let code = await RhwpSmokeRunner.run(environment: environment)
                await environment.shutdown()
                NSApp.reply(toApplicationShouldTerminate: true)
                exit(code)
            }
            return
        }
        // @MX:NOTE: Stage 7 router table-driven tests — --router-tests
        if RhwpRouterTests.shouldRun() {
            Task { @MainActor in
                let code = await RhwpRouterTests.run()
                exit(code)
            }
            return
        }
        syncDefaultTemplateFromSettings()
        setupStatusItem()
        registerHotKey()
        checkAccessibilityPermission()
        observeAppStatus()
        observePopupVisibility()
        observePopupAnchor()
        observeSettingsChanges()
        Self.logger.info("Application launched")
    }

    func applicationWillTerminate(_ notification: Notification) {
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            await environment.shutdown()
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + .milliseconds(800))
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: AppStatus.default.icon, accessibilityDescription: "Inline AI")
        }

        let menu = NSMenu()

        // REQ-E-013: Recent Transformations submenu (placeholder, rebuilt in menuWillOpen)
        let historyItem = NSMenuItem(title: "Recent Transformations", action: nil, keyEquivalent: "")
        let historySubmenu = NSMenu()
        let noHistoryItem = NSMenuItem(title: "No recent transformations", action: nil, keyEquivalent: "")
        noHistoryItem.isEnabled = false
        historySubmenu.addItem(noHistoryItem)
        historyItem.submenu = historySubmenu
        menu.addItem(historyItem)

        let diagnosticsItem = NSMenuItem(title: "Accessibility Diagnostics", action: nil, keyEquivalent: "")
        let diagnosticsSubmenu = NSMenu()
        let noDiagnosticsItem = NSMenuItem(title: "No recent captures", action: nil, keyEquivalent: "")
        noDiagnosticsItem.isEnabled = false
        diagnosticsSubmenu.addItem(noDiagnosticsItem)
        diagnosticsItem.submenu = diagnosticsSubmenu
        menu.addItem(diagnosticsItem)

        menu.addItem(NSMenuItem.separator())

        // REQ-E-014: Quick Prompts section
        for template in PromptTemplate.allPredefined {
            let item = NSMenuItem(
                title: template.displayName,
                action: #selector(selectQuickPrompt(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = template
            // REQ-E-014: AC-E014-3 - checkmark on pre-selected template
            if template.id == preSelectedTemplate.id {
                item.state = .on
            }
            menu.addItem(item)
        }

        menu.addItem(NSMenuItem.separator())

        menu.addItem(NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Reference Library...", action: #selector(openReferenceLibrary), keyEquivalent: "r"))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "About Inline AI", action: #selector(openAbout), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q"))

        menu.delegate = self
        statusItem?.menu = menu
    }

    // MARK: - NSMenuDelegate

    /// Updates history submenu when menu opens
    /// REQ-E-013: Dynamic history submenu with latest entries
    func menuWillOpen(_ menu: NSMenu) {
        Task { @MainActor in
            if let historyItem = menu.item(withTitle: "Recent Transformations") {
                historyItem.submenu = await buildHistorySubmenu()
            }
            if let diagnosticsItem = menu.item(withTitle: "Accessibility Diagnostics") {
                diagnosticsItem.submenu = await buildAccessibilityDiagnosticsSubmenu()
            }
        }
    }

    // MARK: - App Status Observation

    /// Observe viewModel.appStatus changes to update menu bar icon
    /// REQ-S-001: AC-S001-4 - state transitions reflected within 100ms
    private func observeAppStatus() {
        // Use withObservationTracking for @Observable
        withObservationTracking {
            _ = viewModel.appStatus
        } onChange: { [weak self] in
            guard let self = self else { return }
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.updateStatusIcon(self.viewModel.appStatus)
                // Re-register for next change
                self.observeAppStatus()
            }
        }
    }

    /// Observe popup visibility state and keep NSPanel lifecycle in sync.
    private func observePopupVisibility() {
        withObservationTracking {
            _ = viewModel.isVisible
        } onChange: { [weak self] in
            guard let self = self else { return }
            Task { @MainActor [weak self] in
                guard let self = self else { return }

                if self.viewModel.isVisible {
                    if self.popupWindow?.isVisible != true {
                        self.showPopup()
                    }
                } else if self.popupWindow?.isVisible == true {
                    self.popupWindow?.dismissWithAnimation()
                }

                self.observePopupVisibility()
            }
        }
    }

    private func observePopupAnchor() {
        withObservationTracking {
            _ = viewModel.state
            _ = viewModel.popupAnchorRect
        } onChange: { [weak self] in
            guard let self = self else { return }
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if self.popupWindow?.isVisible == true {
                    self.updatePopupLayout()
                }
                self.observePopupAnchor()
            }
        }
    }

    private func observeSettingsChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAPIKeyChanged),
            name: .inlineAIApiKeyDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUserDefaultsChanged),
            name: UserDefaults.didChangeNotification,
            object: nil
        )
    }

    // MARK: - Hotkey

    /// REQ-E-001: Global hotkey registration via KeyboardShortcuts
    private func registerHotKey() {
        environment.hotKeyManager.register { [weak self] in
            self?.handleHotKeyActivation()
        }
    }

    private func handleHotKeyActivation() {
        Self.logger.info("Hotkey activated")
        // Use pre-selected template
        viewModel.selectedTemplate = preSelectedTemplate
        viewModel.activate()
        showPopup()
    }

    // MARK: - Popup Window

    func showPopup() {
        if popupWindow == nil {
            let defaultSize = NSRect(origin: .zero, size: PopupPositioner.defaultPopupSize)
            popupWindow = InlinePopupWindow(contentRect: defaultSize)
            popupWindow?.delegate = self
            let hostingView = NSHostingView(rootView: InlinePopupView(viewModel: viewModel))
            hostingView.wantsLayer = true
            hostingView.layer?.cornerRadius = 12
            hostingView.layer?.masksToBounds = true
            popupWindow?.contentView = hostingView
        }

        popupUsesManualSize = false
        updatePopupLayout()
        // REQ-E-006: Show popup with animated appear transition
        popupWindow?.showWithAnimation()
    }

    func repositionPopup() {
        guard let popupWindow else { return }
        let popupSize = popupWindow.frame.size == .zero ? PopupPositioner.defaultPopupSize : popupWindow.frame.size
        let screenFrame = popupScreenVisibleFrame()

        if let anchorRect = viewModel.popupAnchorRect {
            let origin = PopupPositioner.calculateOrigin(
                anchorRect: anchorRect,
                popupSize: popupSize,
                screenVisibleFrame: screenFrame
            )
            popupWindow.setFrameOrigin(origin)
            return
        }

        let cursorLocation = NSEvent.mouseLocation
        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )
        popupWindow.setFrameOrigin(origin)
    }

    func updatePopupLayout() {
        guard popupWindow != nil else { return }

        if !popupUsesManualSize {
            autosizePopupToFitContent()
        }
        repositionPopup()
    }

    func windowDidResize(_ notification: Notification) {
        guard let popupWindow,
              notification.object as AnyObject? === popupWindow,
              popupWindow.isVisible else {
            return
        }

        if !isAutosizingPopup {
            popupUsesManualSize = true
        }
        repositionPopup()
    }

    private func autosizePopupToFitContent() {
        guard let popupWindow,
              let contentView = popupWindow.contentView else {
            return
        }

        contentView.layoutSubtreeIfNeeded()
        let targetContentSize = PopupPositioner.preferredPopupSize(
            contentFittingSize: contentView.fittingSize,
            currentSize: popupWindow.contentRect(forFrameRect: popupWindow.frame).size,
            screenVisibleFrame: popupScreenVisibleFrame()
        )

        let currentContentSize = popupWindow.contentRect(forFrameRect: popupWindow.frame).size
        guard abs(currentContentSize.width - targetContentSize.width) > 1 ||
                abs(currentContentSize.height - targetContentSize.height) > 1 else {
            return
        }

        isAutosizingPopup = true
        popupWindow.setContentSize(targetContentSize)
        isAutosizingPopup = false
    }

    private func popupScreenVisibleFrame() -> CGRect {
        if let anchorRect = viewModel.popupAnchorRect {
            let anchorPoint = CGPoint(x: anchorRect.midX, y: anchorRect.midY)
            if let screen = NSScreen.screens.first(where: { $0.frame.contains(anchorPoint) }) ?? NSScreen.main {
                return screen.visibleFrame
            }
        }

        let cursorLocation = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(cursorLocation) }) ?? NSScreen.main {
            return screen.visibleFrame
        }

        return .zero
    }

    // MARK: - Accessibility

    /// REQ-E-002: Check and request Accessibility permission on first launch
    private func checkAccessibilityPermission() {
        if !AccessibilityService.isAccessibilityGranted() {
            Self.logger.info("Accessibility permission not granted, requesting")
            AccessibilityService.requestAccessibilityPermission()
        }
    }

    // MARK: - Actions

    @objc private func openSettings() {
        // REQ-E-001: AC-E001-1 - Open Settings window from menu bar
        SettingsWindowController.shared.showSettings()
        Self.logger.info("Settings opened")
    }

    @objc private func openReferenceLibrary() {
        if referenceLibraryWindowController == nil {
            referenceLibraryWindowController = ReferenceLibraryWindowController(
                referenceVaultService: environment.referenceVaultService(),
                documentImportService: environment.documentImportService,
                pendingReferenceHandoffService: environment.pendingReferenceHandoffService()
            )
        }
        referenceLibraryWindowController?.showReferenceLibrary()
        Self.logger.info("Reference library opened")
    }

    @objc private func openAbout() {
        NSApplication.shared.orderFrontStandardAboutPanel(nil)
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    @objc private func handleAPIKeyChanged() {
        environment.invalidateAPIClient()
        Self.logger.info("Claude API client invalidated after API key update")
    }

    @objc private func handleUserDefaultsChanged() {
        syncDefaultTemplateFromSettings()
    }

    /// Handle quick prompt selection from menu
    /// REQ-E-014: AC-E014-2 - pre-select template for next popup
    @objc private func selectQuickPrompt(_ sender: NSMenuItem) {
        guard let template = sender.representedObject as? PromptTemplate else { return }
        preSelectedTemplate = template
        viewModel.selectedTemplate = template
        Self.logger.info("Pre-selected template: \(template.displayName)")
        updateQuickPromptCheckmarks(selected: template)
    }

    private func syncDefaultTemplateFromSettings() {
        guard let storedValue = UserDefaults.standard.string(forKey: SettingsStorageKey.defaultTemplateId.rawValue) else {
            return
        }

        let template: PromptTemplate
        if let resolved = PromptTemplate.fromId(storedValue) {
            template = resolved
        } else if let migrated = PromptTemplate.allPredefined.first(where: { $0.displayName == storedValue }) {
            template = migrated
            UserDefaults.standard.set(migrated.id, forKey: SettingsStorageKey.defaultTemplateId.rawValue)
        } else {
            return
        }

        preSelectedTemplate = template
        viewModel.selectedTemplate = template
        updateQuickPromptCheckmarks(selected: template)
    }

    private func updateQuickPromptCheckmarks(selected template: PromptTemplate) {
        if let menu = statusItem?.menu {
            for item in menu.items {
                if let itemTemplate = item.representedObject as? PromptTemplate {
                    item.state = (itemTemplate.id == template.id) ? .on : .off
                }
            }
        }
    }
}

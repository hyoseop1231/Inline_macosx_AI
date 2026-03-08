import SwiftUI

// @MX:NOTE: Main entry point for the InlineAI menu bar application
// REQ-U-001: Menu bar only application with no Dock icon (LSUIElement=YES)
@main
struct InlineAIApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

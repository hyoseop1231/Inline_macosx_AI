import AppKit
import SwiftUI

final class ReferenceLibraryWindow: NSWindow {
    private enum Constants {
        static let defaultWidth: CGFloat = 560
        static let defaultHeight: CGFloat = 500
        static let minWidth: CGFloat = 500
        static let minHeight: CGFloat = 420
    }

    init(viewModel: ReferenceLibraryViewModel) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Constants.defaultWidth, height: Constants.defaultHeight),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        title = "Reference Library"
        minSize = NSSize(width: Constants.minWidth, height: Constants.minHeight)
        level = .normal
        center()
        isMovableByWindowBackground = true
        setFrameAutosaveName("ReferenceLibraryWindow")

        let hostingView = NSHostingView(rootView: ReferenceLibraryView(viewModel: viewModel))
        hostingView.translatesAutoresizingMaskIntoConstraints = true
        hostingView.autoresizingMask = [.width, .height]
        contentView = hostingView
    }
}

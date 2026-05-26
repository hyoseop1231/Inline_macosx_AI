import AppKit
import Foundation
import OSLog

// @MX:NOTE: Opens HWP/HWPX documents in the HOP desktop app (github.com/golbin/hop)
// @MX:NOTE: HOP v0.1.7 registers file associations (.hwp/.hwpx) but does NOT expose
//           a `hop://` URL scheme — see /Volumes/data_Ssd/Development/hwp-hwpx-integration/README.md §8.3
//           Therefore we use NSWorkspace with the explicit HOP bundle, or fall back
//           to `open -a HOP <path>` via Process.
// @MX:SPEC: HWP-HWPX-INTEGRATION v2.0 Phase 3

public enum HopLauncherError: LocalizedError, Sendable {
    case hopNotInstalled
    case fileNotFound(String)
    case launchFailed(String)

    public var errorDescription: String? {
        switch self {
        case .hopNotInstalled:
            return "HOP is not installed. Download from https://github.com/golbin/hop/releases"
        case .fileNotFound(let path):
            return "File not found: \(path)"
        case .launchFailed(let message):
            return "Failed to launch HOP: \(message)"
        }
    }
}

/// Thin wrapper around NSWorkspace / `open` to hand a .hwp / .hwpx file to HOP.
///
/// Triangle integration: rhwp-mcp saves the edited document → HopLauncher opens it
/// in HOP for visual preview → user can verify with Hancom Office if needed.
public struct HopLauncher: Sendable {
    private static let logger = Logger(
        subsystem: "com.hyoseopkim.inline-ai",
        category: "HopLauncher",
    )

    /// Common bundle identifiers HOP ships under. Checked in order.
    public static let knownBundleIdentifiers: [String] = [
        "com.golbin.hop",
        "com.golbin.hop-desktop",
    ]

    /// Human-readable app name for fallback `open -a` invocation.
    public static let appName = "HOP"

    public init() {}

    /// Returns true if HOP appears to be installed on this machine.
    public func isInstalled() -> Bool {
        return resolveBundleURL() != nil
    }

    /// Resolve HOP's bundle URL via LaunchServices by bundle identifier, then by name.
    public func resolveBundleURL() -> URL? {
        let workspace = NSWorkspace.shared
        for bundleID in Self.knownBundleIdentifiers {
            if let url = workspace.urlForApplication(withBundleIdentifier: bundleID) {
                return url
            }
        }
        // Fallback: search Applications folders by display name.
        let fileManager = FileManager.default
        let candidates: [URL] = [
            URL(fileURLWithPath: "/Applications/HOP.app"),
            URL(fileURLWithPath: "/Applications/HOP-desktop.app"),
            fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Applications/HOP.app"),
        ]
        return candidates.first { fileManager.fileExists(atPath: $0.path) }
    }

    /// Open an .hwp or .hwpx file in HOP.
    ///
    /// Preferred path: NSWorkspace.open(_:withApplicationAt:configuration:completionHandler:).
    /// Fallback: `/usr/bin/open -a HOP <path>`.
    ///
    /// - Parameter fileURL: Absolute file URL to the .hwp or .hwpx document.
    /// - Throws: HopLauncherError on failure.
    public func open(fileURL: URL) async throws {
        let path = fileURL.path
        guard FileManager.default.fileExists(atPath: path) else {
            throw HopLauncherError.fileNotFound(path)
        }

        if let hopBundle = resolveBundleURL() {
            Self.logger.info("Opening \(path, privacy: .public) in HOP at \(hopBundle.path, privacy: .public)")
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                NSWorkspace.shared.open(
                    [fileURL],
                    withApplicationAt: hopBundle,
                    configuration: config,
                    completionHandler: { _, error in
                        if let error {
                            cont.resume(throwing: HopLauncherError.launchFailed(error.localizedDescription))
                        } else {
                            cont.resume()
                        }
                    },
                )
            }
            return
        }

        // Bundle not resolved — try the generic `open -a HOP` fallback.
        Self.logger.notice("HOP bundle not found via LaunchServices; attempting `open -a HOP` fallback.")
        try await runOpenFallback(path: path)
    }

    private func runOpenFallback(path: String) async throws {
        let process = Process()
        process.launchPath = "/usr/bin/open"
        process.arguments = ["-a", Self.appName, path]

        let stderrPipe = Pipe()
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            throw HopLauncherError.launchFailed("process.run: \(error.localizedDescription)")
        }

        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let stderrData = try? stderrPipe.fileHandleForReading.readToEnd()
            let stderrText = stderrData.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            if stderrText.contains("Unable to find application") {
                throw HopLauncherError.hopNotInstalled
            }
            throw HopLauncherError.launchFailed(
                "open -a HOP exited with status \(process.terminationStatus): \(stderrText)",
            )
        }
    }
}

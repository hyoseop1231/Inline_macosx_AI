import Foundation

// @MX:NOTE: AppContext captures source application metadata for text injection
// REQ-E-003: Text capture includes source app context (bundle ID, process ID, window title)
struct AppContext: Sendable, Equatable {
    let bundleID: String
    let processID: Int32
    let windowTitle: String?
}

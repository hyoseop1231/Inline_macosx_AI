import Foundation

// @MX:NOTE: FormatMode determines text transformation output format
// REQ-E-006: AI text transformation format selection
enum FormatMode: String, Sendable, Codable, Equatable, Hashable {
    case textOnly
    case richText
    case hwpxDirect

    static let `default`: FormatMode = .textOnly
}

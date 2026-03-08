import SwiftUI

// @MX:NOTE: [AUTO] CharacterCountLabel shows captured text character count with warning threshold
// REQ-E-012: Character count display, orange color at 10K+

/// Displays character count with visual warning when exceeding threshold
struct CharacterCountLabel: View {
    let characterCount: Int

    private static let warningThreshold = 10_000

    var body: some View {
        HStack(spacing: 4) {
            Text(formattedCount)
                .font(.caption)
                .foregroundColor(isWarning ? .orange : .secondary)
            Text("characters")
                .font(.caption)
                .foregroundColor(isWarning ? .orange : .secondary)
        }
        .accessibilityLabel("\(formattedCount) characters")
    }

    private var formattedCount: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: characterCount)) ?? "\(characterCount)"
    }

    private var isWarning: Bool {
        characterCount >= Self.warningThreshold
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    VStack {
        CharacterCountLabel(characterCount: 1_234)
        CharacterCountLabel(characterCount: 10_001)
    }
    .padding()
}
#endif

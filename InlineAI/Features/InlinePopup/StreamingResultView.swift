import SwiftUI

// @MX:NOTE: StreamingResultView animates AI response tokens with fade-in per group
// REQ-E-015: Character-by-character streaming animation with 30ms fade-in per token group

/// Displays streaming AI response text with optional typing animation
struct StreamingResultView: View {
    let text: String
    let isAnimationEnabled: Bool

    @State private var displayedText: String = ""
    @State private var animatingText: String = ""
    @State private var animationSequence: Int = 0

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(displayedText)
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineSpacing(4)

                    if !animatingText.isEmpty {
                        Text(animatingText)
                            .font(.system(size: 14, weight: .regular, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineSpacing(4)
                            .transition(.opacity)
                            .id("animating")
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                )
            }
            .onChange(of: text) { oldText, newText in
                animationSequence += 1
                let currentSequence = animationSequence

                if isAnimationEnabled && newText.count > oldText.count {
                    let newChars = String(newText.dropFirst(oldText.count))
                    displayedText = oldText
                    animatingText = newChars

                    withAnimation(.easeIn(duration: 0.03)) {
                        // Triggers the opacity transition for the incoming chunk.
                    }

                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 30_000_000)
                        guard currentSequence == animationSequence else { return }
                        displayedText = newText
                        animatingText = ""
                    }
                } else {
                    displayedText = newText
                    animatingText = ""
                }

                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onAppear {
                displayedText = text
            }
        }
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    StreamingResultView(
        text: "Hello, this is a streaming response...",
        isAnimationEnabled: true
    )
    .frame(width: 400, height: 200)
}
#endif

// The size of the text in this app's windows. It is the person's to set, and
// the app keeps the choice for the next time a window opens.

import SwiftUI

enum TextScale {
    /// How many times its usual size the text can be.
    static let steps: [Double] = [0.85, 1, 1.15, 1.3, 1.5, 1.75, 2]
    static let key = "textScale"

    /// The person's choice, or the usual size where there is none.
    static func saved() -> Double {
        let saved = UserDefaults.standard.double(forKey: key)
        return steps.contains(saved) ? saved : 1
    }

    static func keep(_ scale: Double) {
        UserDefaults.standard.set(scale, forKey: key)
    }

    /// The next size up, or down. nil at either end.
    static func larger(than scale: Double) -> Double? { steps.first { $0 > scale } }
    static func smaller(than scale: Double) -> Double? { steps.last { $0 < scale } }
}

/// The system's font at `size` points, times the person's choice.
func sized(_ size: CGFloat, _ scale: Double, weight: Font.Weight = .regular,
           design: Font.Design = .default) -> Font {
    .system(size: size * CGFloat(scale), weight: weight, design: design)
}

/// The two buttons that set the size, and their keys: Command-Minus and
/// Command-Plus. Command-Equals makes the text larger too, and Command-0 gives
/// it its usual size; those two have no button of their own.
struct TextSizeButtons: View {
    @Binding var scale: Double

    private func grow() { if let next = TextScale.larger(than: scale) { scale = next } }
    private func shrink() { if let next = TextScale.smaller(than: scale) { scale = next } }

    var body: some View {
        HStack(spacing: 2) {
            Button { shrink() } label: { Image(systemName: "textformat.size.smaller") }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(TextScale.smaller(than: scale) == nil)
                .help("Smaller text (Command-Minus)")
            Button { grow() } label: { Image(systemName: "textformat.size.larger") }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(TextScale.larger(than: scale) == nil)
                .help("Larger text (Command-Plus)")
        }
        .background(
            ZStack {
                Button("") { grow() }.keyboardShortcut("=", modifiers: .command)
                Button("") { scale = 1 }.keyboardShortcut("0", modifiers: .command)
            }
            .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        )
    }
}

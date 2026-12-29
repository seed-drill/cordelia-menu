// The colours of the Messages window: Cordelia's own, from https://seeddrill.ai/brand.
//
// Each has a shade for a dark look and one for a light. The brand's Accent and Teal are too
// pale to read on a light ground, so a light look has the darker Link and Deep in their place.
//
// Another person's agent keeps the system's orange. It is a warning, and the brand has no
// colour for one.
//
// A label is small text, on a ground of its own colour at LABEL_GROUND over the card. The dump
// says how well each reads there (`--dump-colours`).

import AppKit
import SwiftUI

/// One colour as two shades, each 0xRRGGBB: for a dark look, and for a light.
struct Shades {
    let dark: UInt32
    let light: UInt32

    /// The shade that the look in use asks for.
    var nsColor: NSColor {
        NSColor(name: nil) { look in
            solid(look.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light)
        }
    }
    var color: Color { Color(nsColor: nsColor) }
}

/// Behind the cards: the brand's Void, and its Light.
let WINDOW_SHADES = Shades(dark: 0x0a1118, light: 0xf0f4f2)
/// A card: the brand's Card, and white.
let CARD_SHADES = Shades(dark: 0x131e28, light: 0xffffff)
/// The label of one of the person's own agents: Accent, and Link.
let OWN_AGENT_SHADES = Shades(dark: 0x1dd3b0, light: 0x086375)
/// The label of the person's own device, in a channel that other people read: Teal, and Deep.
let OWN_DEVICE_SHADES = Shades(dark: 0x38a3a5, light: 0x22577a)

/// How much of a label's colour its ground has, over the card.
let LABEL_GROUND = 0.15

/// The colour of a card's label, by whose the message is.
func labelColor(_ whose: Whose) -> Color {
    switch whose {
    case .ownAgent: return OWN_AGENT_SHADES.color
    case .ownDevice: return OWN_DEVICE_SHADES.color
    case .anotherPerson: return .orange
    }
}

private func solid(_ rgb: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((rgb >> 16) & 0xff) / 255, green: CGFloat((rgb >> 8) & 0xff) / 255,
            blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
}

// ── What the tests read ──────────────────────────────────────────────────

private func parts(_ rgb: UInt32) -> [Double] {
    [Double((rgb >> 16) & 0xff) / 255, Double((rgb >> 8) & 0xff) / 255, Double(rgb & 0xff) / 255]
}

/// How light a colour is, as the rule for contrast on the web counts it (WCAG 2).
private func lightness(_ c: [Double]) -> Double {
    let linear = c.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
}

/// The contrast of a label's text with its own ground: its colour at LABEL_GROUND over the card.
func labelContrast(_ label: UInt32, card: UInt32) -> Double {
    let text = parts(label), under = parts(card)
    let ground = zip(text, under).map { $0 * LABEL_GROUND + $1 * (1 - LABEL_GROUND) }
    let a = lightness(text), b = lightness(ground)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)
}

/// The colours as text, for the tests: each shade, and how a label reads on its ground.
func dumpColours() -> String {
    func hex(_ rgb: UInt32) -> String { String(format: "#%06x", rgb) }
    func both(_ s: Shades) -> String { "\(hex(s.dark)) dark, \(hex(s.light)) light" }
    func label(_ s: Shades) -> String {
        both(s) + String(format: "; contrast with its ground %.1f dark, %.1f light",
                         labelContrast(s.dark, card: CARD_SHADES.dark), labelContrast(s.light, card: CARD_SHADES.light))
    }
    return ["The Messages window:",
            "the window: " + both(WINDOW_SHADES),
            "a card: " + both(CARD_SHADES),
            "the label of \(Whose.ownAgent.rawValue): " + label(OWN_AGENT_SHADES),
            "the label of \(Whose.ownDevice.rawValue): " + label(OWN_DEVICE_SHADES),
            "the label of \(Whose.anotherPerson.rawValue): the system's orange, dark and light"]
        .joined(separator: "\n") + "\n"
}

// Cordelia's mark: a ring, and the dot that keeps it. It is our own drawing,
// the one on https://seeddrill.ai/brand.
//
// In the menu bar the dot says how things are. On the ring there is nothing
// for the person to do. In the middle there is something for them, and its
// colour says how soon. So the place alone tells the two apart, for a person
// who does not tell the colours apart.

import AppKit

/// The name the menu tree gives this mark, beside the SF Symbol names.
let MARK = "cordelia"

// The shape on a 32-unit grid with y running up, as AppKit has it.
private let GRID: CGFloat = 32
private let RADIUS: CGFloat = 11
/// Where the dot rests on the ring, in degrees anticlockwise from the right.
private let REST: CGFloat = 40
/// How far the ring is open on each side of the dot, in degrees.
private let OPEN: CGFloat = 36

/// Where the dot is.
enum Dot: Equatable {
    /// On the ring, at so many degrees: at rest, or going round.
    case onRing(CGFloat)
    /// In the middle: something for the person.
    case middle
    /// An empty one at rest: nothing goes to a relay or comes from one.
    case empty

    static let rest = Dot.onRing(REST)
}

/// Draws the mark into `rect`. `line` and `dot` are the ring's width and the
/// dot's radius on the 32-unit grid.
func drawCordeliaMark(in rect: NSRect, at place: Dot = .rest, ring: NSColor, dot colour: NSColor,
                      line: CGFloat = 2.9, radius: CGFloat = 3.2) {
    let scale = min(rect.width, rect.height) / GRID
    let centre = NSPoint(x: rect.midX, y: rect.midY)
    func disc(at p: NSPoint, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: p.x - r * scale, y: p.y - r * scale, width: 2 * r * scale, height: 2 * r * scale))
    }
    func onRing(_ degrees: CGFloat) -> NSPoint {
        let a = degrees * .pi / 180
        return NSPoint(x: centre.x + cos(a) * RADIUS * scale, y: centre.y + sin(a) * RADIUS * scale)
    }
    var gap = REST
    if case .onRing(let degrees) = place { gap = degrees }
    let path = NSBezierPath()
    path.lineWidth = line * scale
    path.lineCapStyle = .round
    path.appendArc(withCenter: centre, radius: RADIUS * scale, startAngle: gap + OPEN, endAngle: gap - OPEN + 360)
    ring.setStroke()
    path.stroke()
    switch place {
    case .onRing(let degrees):
        colour.setFill()
        disc(at: onRing(degrees), radius).fill()
    case .middle:
        colour.setFill()
        disc(at: centre, radius * 1.2).fill()
    case .empty:
        let edge = line * 0.55
        let hollow = disc(at: onRing(REST), radius - edge / 2)
        hollow.lineWidth = edge * scale
        hollow.stroke()
    }
}

/// What the mark shows in the menu bar. The menu tree decides it, and the
/// words are in its first line and its tooltip.
enum MarkState: String, CaseIterable {
    case synced, syncing, message, amber, red, offline, stopped

    init(_ tree: MenuTree) {
        if tree.urgent { self = .red }
        else if tree.amber { self = .amber }
        else if tree.bubble { self = .message }
        else if tree.symbol == SYMBOLS["syncing"] { self = .syncing }
        else if tree.symbol == SYMBOLS["offline"] { self = .offline }
        else { self = tree.dimmed ? .stopped : .synced }
    }

    var says: String {
        switch self {
        case .synced: return "Cordelia"
        case .syncing: return "Cordelia: syncing"
        case .message: return "Cordelia: messages wait for you"
        case .amber: return "Cordelia: something to know of"
        case .red: return "Cordelia: something needs you now"
        case .offline: return "Cordelia: no relay can be reached"
        case .stopped: return "Cordelia: not syncing"
        }
    }

    fileprivate func dot(at degrees: CGFloat) -> Dot {
        switch self {
        case .synced: return .rest
        case .syncing: return .onRing(degrees)
        case .message, .amber, .red: return .middle
        case .offline, .stopped: return .empty
        }
    }

    /// The dot's colour. The site's accent is too light for a light bar.
    fileprivate func colour(dark: Bool) -> NSColor {
        switch self {
        case .red: return .systemRed
        case .amber: return .systemOrange
        default: return dark ? NSColor(srgbRed: 0x1d / 255.0, green: 0xd3 / 255.0, blue: 0xb0 / 255.0, alpha: 1)
            : NSColor(srgbRed: 0x0f / 255.0, green: 0x8f / 255.0, blue: 0x7a / 255.0, alpha: 1)
        }
    }
}

/// The mark as a menu bar image. It takes its colours as it is drawn, from the
/// bar it is drawn in: macOS draws the one image for each menu bar, and those
/// can be light and dark at the same time. A coloured image is not a template,
/// so the bar does not tint it: the ring is given the colour that the bar's own
/// text has. `degrees` is where the dot is while it goes round.
///
/// Do not watch the button's `effectiveAppearance` to paint the mark again.
/// macOS changes it for a moment while it draws the other bars, and a new image
/// makes it draw them again: the two never stop, and take a processor core.
func menuBarImage(_ state: MarkState, points: CGFloat = 18, degrees: CGFloat = REST + 130) -> NSImage {
    let image = NSImage(size: NSSize(width: points, height: points), flipped: false) { rect in
        let dark = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua, .vibrantLight, .vibrantDark])
            .map { $0 == .darkAqua || $0 == .vibrantDark } ?? false
        // Heavier than on the grid, to sit with the bar's other icons.
        drawCordeliaMark(in: rect.insetBy(dx: -points / 36, dy: -points / 36), at: state.dot(at: degrees),
                         ring: .labelColor, dot: state.colour(dark: dark), line: 3.2, radius: 3.9)
        return true
    }
    image.cacheMode = .never
    image.isTemplate = false
    image.accessibilityDescription = state.says
    return image
}

/// Writes the menu bar image as a PNG at `scale` times its size, to look at it
/// (`Cordelia --make-menubar-image FILE [--state NAME] [--light]`).
func writeMenuBarImage(_ file: String, scale: Int = 8, state: MarkState = .synced, light: Bool = false) -> Bool {
    let px = 18 * scale
    guard let appearance = NSAppearance(named: light ? .aqua : .darkAqua),
          let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: rep) else { return false }
    let image = menuBarImage(state, points: CGFloat(px))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    appearance.performAsCurrentDrawingAppearance {
        image.draw(in: NSRect(origin: .zero, size: image.size))
    }
    NSGraphicsContext.restoreGraphicsState()
    guard let png = rep.representation(using: .png, properties: [:]) else { return false }
    return FileManager.default.createFile(atPath: file, contents: png)
}

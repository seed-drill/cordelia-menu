import QtQuick
import qs.Commons as Commons

// Cordelia's mark, a ring and the dot that keeps it: the one on
// https://seeddrill.ai/brand, and in the Mac's menu bar, which
// macos/app/Sources/Mark.swift draws. A change of the shape goes in both.
//
// The dot says how things are. On the ring there is nothing for the person to
// do. In the middle there is something for them, and its colour says how soon.
// So the place alone tells the two apart, for a person who does not tell the
// colours apart.
Item {
  id: root

  // The menu's icon: synced, syncing, message, amber, red, offline or stopped.
  property string sign: "synced"
  property color ring: "white"
  property color urgent: Commons.Color.urgent
  // In the bar it is a little heavier and larger, to sit with the other icons.
  property bool inBar: false

  readonly property string place: ["message", "amber", "red"].indexOf(sign) >= 0 ? "middle"
    : ["offline", "stopped"].indexOf(sign) >= 0 ? "empty" : "ring"
  // The site's accent is too light for a light bar.
  readonly property color mint: ring.hslLightness < 0.5 ? "#0f8f7a" : "#1dd3b0"
  readonly property color dot: sign === "red" ? urgent : sign === "amber" ? Commons.Color.warning : mint
  // How far round the ring the dot is from its rest, in degrees clockwise.
  property int turn: 0

  function hex(c) {
    return "#" + [c.r, c.g, c.b].map(function(v) { return ("0" + Math.round(v * 255).toString(16)).slice(-2) }).join("")
  }

  // On a grid of 32: a ring of radius 11, open for 36 degrees on each side of
  // the dot, which rests at 40 degrees above the right.
  function drawing() {
    var line = inBar ? 3.2 : 2.9
    var radius = inBar ? 3.9 : 3.2
    var edge = line * 0.55
    var circle = place === "middle" ? 'cx="16" cy="16" r="' + radius * 1.2 + '" fill="' + hex(dot) + '"'
      : place === "ring" ? 'cx="24.426" cy="8.929" r="' + radius + '" fill="' + hex(dot) + '"'
      : 'cx="24.426" cy="8.929" r="' + (radius - edge / 2) + '" fill="none" stroke="' + hex(ring) + '" stroke-width="' + edge + '"'
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="' + (inBar ? "0.9 0.9 30.2 30.2" : "0 0 32 32") + '">'
      + '<g transform="rotate(' + turn + ' 16 16)">'
      + '<path d="M18.661 5.327 A11 11 0 1 0 26.973 15.233" fill="none" stroke="' + hex(ring) + '" stroke-width="' + line + '" stroke-linecap="round"/>'
      + '<circle ' + circle + '/></g></svg>'
  }

  // The dot goes round while memory syncs. Where the person wants no motion,
  // it stands at another place of the ring.
  Timer {
    interval: 66
    repeat: true
    running: root.sign === "syncing" && root.visible && !Commons.Style.reduceMotion
    onTriggered: root.turn = (root.turn + 15) % 360
    onRunningChanged: if (!running) root.turn = 0
  }
  Binding on turn { when: root.sign === "syncing" && Commons.Style.reduceMotion; value: -130 }

  Image {
    anchors.fill: parent
    fillMode: Image.PreserveAspectFit
    opacity: root.ring.a
    source: "data:image/svg+xml;utf8," + encodeURIComponent(root.drawing())
    // Drawn at the pixels it is shown at, so it stays sharp at any scale.
    readonly property int pixels: Math.round(Math.min(width, height) * Screen.devicePixelRatio)
    sourceSize: Qt.size(pixels, pixels)
  }
}

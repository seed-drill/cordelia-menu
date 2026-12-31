pragma Singleton
import QtQuick

QtObject {
  property color foreground: "#cacccc"
  property color background: "#101315"
  property color accent: "#cacccc"
  property color urgent: "#a55555"
  property color warning: "#c4a35a"
  readonly property QtObject popups: QtObject { property color background: "#101315" }
}

pragma Singleton
import QtQuick

QtObject {
  property bool reduceMotion: false
  function space(px) { return px }
  readonly property QtObject font: QtObject {
    property string family: "monospace"
    property int caption: 10
    property int body: 12
    property int icon: 14
    property int heading: 16
    property int display: 24
  }
}

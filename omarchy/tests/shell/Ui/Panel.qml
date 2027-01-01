import QtQuick

Item {
  property var bar: null
  property string moduleName
  property var settings: ({})
  property string ipcTarget
  property bool opened: false
  property color barForeground: "#cacccc"
  function open() { opened = true }
  function close() { opened = false }
  function toggle() { opened ? close() : open() }
  function switchPanel(direction) { return false }
}

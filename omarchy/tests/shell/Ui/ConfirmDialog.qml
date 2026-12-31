import QtQuick

Item {
  property bool opened
  property string message
  property string confirmText
  property int selectedIndex: 1
  property color background
  property color foreground
  property string fontFamily
  signal canceled()
  signal confirmed()
  function handleKey(event) { return false }
}

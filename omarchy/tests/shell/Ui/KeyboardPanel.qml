import QtQuick

Item {
  property Item anchorItem
  property var owner
  property var bar
  property bool open
  property Item focusTarget
  property int contentWidth
  property int contentHeight
  function fittedContentWidth(width) { return width }
  function fittedContentHeight(height, most) { return Math.min(height, most) }
  width: contentWidth
  height: contentHeight
}

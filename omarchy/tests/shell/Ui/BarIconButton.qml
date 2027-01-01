import QtQuick

Item {
  property var bar
  property string text
  property Component iconComponent
  property color foreground
  property string tooltipText
  signal pressed(int button)
  Loader { sourceComponent: parent.iconComponent }
}

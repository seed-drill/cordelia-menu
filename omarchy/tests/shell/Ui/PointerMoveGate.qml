import QtQuick

// No mouse moves here. Without a desktop Qt still tells a row that comes under
// its pointer that it does.
QtObject {
  property Item referenceItem
  function reset() {}
  function moved(item, mouse) { return false }
}

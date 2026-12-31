import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Menu.js" as Menu

// Cordelia in the bar. The icon, the tip and the rows are the node's, from
// `cordelia menu --json`: the panel draws them, and does what a row says.
Panel {
  id: root
  moduleName: "seeddrill.cordelia"
  ipcTarget: "seeddrill.cordelia"

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.4)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  // Before the first answer nothing is known, and where none comes the person
  // should know of it.
  readonly property string sign: cordelia.menu ? cordelia.menu.icon : cordelia.noAnswer ? "amber" : "stopped"
  readonly property color barColor: sign === "amber" ? Commons.Color.warning
    : sign === "stopped" || sign === "offline" ? Qt.darker(barForeground, 1.55) : barForeground

  // The rows that are open, one at each depth.
  property var openRows: []
  // The person's messages stand in the place of the menu while they are read.
  readonly property bool reads: cordelia.messages !== null
  readonly property var rows: reads ? Menu.drawn([{ title: "Back to the menu", mine: { back: true } }, { line: true }].concat(cordelia.messages), [], true)
    : cordelia.menu ? Menu.drawn(cordelia.menu.rows, openRows, cordelia.menu.own === true) : []
  // What the panel itself has to say. It stays in view above the rows.
  readonly property var notes: Menu.drawn(ownWords(), [], true)
  // The row under the cursor, by what it is, since the rows can change beneath it.
  property int cursor: 0
  property string cursorKey: ""
  property bool cursorActive: false
  // What was asked before a `run`, until the person says yes or no.
  property var asked: null

  function ownWords() {
    var says = []
    if (cordelia.noAnswer) says.push({ title: "Cordelia does not answer", detail: cordelia.menu ? "This is its last menu." : "", level: "amber" })
    if (cordelia.working) says.push({ title: "Working", detail: "This can take some minutes. You can close the panel." })
    if (cordelia.said !== "") says.push({ title: cordelia.said, level: cordelia.failed ? "red" : "" })
    return says.length > 0 && cordelia.menu ? says.concat({ line: true }) : says
  }

  function glyph(name) {
    if (name === "red") return "󰀦"      // md-alert
    if (name === "amber") return "󰀪"    // md-alert-outline
    if (name === "syncing") return "󰓦"  // md-sync
    if (name === "offline") return "󰅤"  // md-cloud-off-outline
    if (name === "messages") return "󰭹" // md-chat
    if (name === "memory") return "󰍛"   // md-memory
    if (name === "channel") return "󰐣"  // md-pound
    if (name === "mark") return "󰄬"     // md-check
    return ""
  }

  function acts(row) { return row !== undefined && (row.opens === true || !!row.does) }
  // One command runs at a time.
  function waits(row) { return cordelia.working && !!row.does && !!(row.does.run || row.does.start || row.does.mark) }

  function pointAt(index) {
    cursor = index
    cursorKey = rows[index].key
    cursorActive = true
  }

  function activate() {
    var row = rows[cursor]
    if (!cursorActive || !acts(row) || waits(row)) return
    var does = row.does
    if (row.opens) openRows = openRows.slice(0, row.depth).concat(row.isOpen ? [] : { title: row.title, back: row.back })
    else if (does.back) cordelia.messages = null
    else if (does.messages) cordelia.readMessages()
    else if (does.ask) asked = does
    else carryOut(does)
  }

  function carryOut(does) {
    cordelia.carryOut(does)
    if (does.terminal || does.open || does.page) close()
  }

  // The next row up or down that does something.
  function moveCursor(dy) {
    if (!cursorActive && acts(rows[cursor])) return pointAt(cursor)
    for (var i = cursor + dy; i >= 0 && i < rows.length; i += dy) {
      if (!acts(rows[i])) continue
      if (list.reveal(i, dy)) pointAt(i)
      return
    }
  }

  // Forward opens the list of a row, and back closes the list that the cursor is in.
  function moveAcross(dx) {
    var row = rows[cursor]
    if (dx < 0 && reads) cordelia.messages = null
    else if (!cursorActive || row === undefined) return
    else if (dx > 0 ? row.opens && !row.isOpen : row.isOpen) activate()
    else if (dx < 0 && row.depth > 0) {
      for (var i = cursor; rows[i].depth >= row.depth; i--) continue
      pointAt(i)
      activate()
    }
  }

  onRowsChanged: {
    var at = rows.findIndex(function(row) { return row.key === cursorKey })
    if (at >= 0) cursor = at
    else cursorActive = false
    cursor = Math.max(0, Math.min(cursor, rows.length - 1))
  }
  onReadsChanged: { cursor = 0; cursorActive = false; list.contentY = 0 }
  onOpenedChanged: {
    asked = null
    cordelia.messages = null
    if (!opened) {
      if (!cordelia.working) cordelia.say("", false)
      return
    }
    openRows = []
    cursor = 0
    cursorActive = false
    list.contentY = 0
    cordelia.refresh()
    Qt.callLater(function() { keys.forceActiveFocus() })
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Service {
    id: cordelia
    settings: root.settings
    onMenuChanged: root.openRows = Menu.follow(menu.rows, root.openRows)
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.glyph(root.sign)
    iconComponent: text === "" ? barMark : null
    foreground: root.barColor
    // The bar highlights red, and never amber.
    active: root.sign === "red"
    tooltipText: cordelia.noAnswer ? "Cordelia does not answer" : cordelia.menu ? cordelia.menu.tip : "Cordelia"
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) cordelia.refresh()
      else root.toggle()
    }
  }

  // The mark, with a speech bubble at its corner where messages wait.
  Component {
    id: barMark
    Item {
      Mark { anchors.fill: parent; color: root.barColor }
      Words {
        visible: root.sign === "message"
        anchors { top: parent.top; right: parent.right; topMargin: -parent.height * 0.2; rightMargin: -parent.width * 0.25 }
        text: root.glyph("messages")
        color: root.barColor
        font.pixelSize: Math.max(6, Math.round(parent.height * 0.6))
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keys
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(head.implicitHeight + column.implicitHeight, Style.space(640))

    PanelKeyCatcher {
      id: keys
      anchors.fill: parent
      blocked: root.asked !== null
      onMoveRequested: function(dx, dy) { if (dy !== 0) root.moveCursor(dy); else root.moveAcross(dx) }
      onActivateRequested: root.activate()
      onCloseRequested: { if (root.reads) cordelia.messages = null; else root.close() }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(key) {
        if (key !== "r" && key !== "R") return
        cordelia.refresh()
        if (root.reads) cordelia.readMessages()
      }

      Column {
        id: head
        width: parent.width
        spacing: Style.space(2)

        PanelHero {
          title: "Cordelia"
          foreground: root.foreground
          fontFamily: root.fontFamily
          iconComponent: Component {
            Item {
              width: Style.font.display * 1.15
              height: width
              Mark { anchors.fill: parent; color: root.foreground }
            }
          }
        }
        Item { width: 1; height: Style.space(8) }
        Repeater {
          model: root.notes
          MenuRow { required property var modelData; row: modelData; index: -1 }
        }
      }

      Flickable {
        id: list
        anchors { top: head.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        // Brings a row into view, with the words above it that no key stops at.
        // It says no where that is more than a view away, and goes one view on:
        // so the keys also reach the words between two rows.
        function reveal(index, dy) {
          var first = index
          while (first > 0 && !root.acts(root.rows[first - 1])) first--
          var top = repeater.itemAt(first).y
          var item = repeater.itemAt(index)
          var bottom = item.y + item.height
          var last = Math.max(0, contentHeight - height)
          var away = dy > 0 ? bottom - contentY - height : contentY - bottom
          pointer.reset()
          if (away > height) {
            contentY = Math.max(0, Math.min(last, contentY + dy * height * 0.9))
            return false
          }
          if (top < contentY) contentY = top
          if (bottom > contentY + height) contentY = Math.min(last, bottom - height)
          return true
        }

        Column {
          id: column
          width: list.width
          spacing: Style.space(2)

          Repeater {
            id: repeater
            model: root.rows.length
            MenuRow { required index; row: root.rows[index] || ({ line: true, depth: 0 }) }
          }
        }
      }

      // The mouse takes the cursor only as it moves, and not as rows move under it.
      PointerMoveGate { id: pointer; referenceItem: keys }

      ConfirmDialog {
        anchors.fill: parent
        opened: root.asked !== null
        message: root.asked ? root.asked.ask.question + "\n\n" + root.asked.ask.detail : ""
        confirmText: root.asked ? root.asked.ask.yes : ""
        foreground: root.foreground
        background: Commons.Color.popups.background
        fontFamily: root.fontFamily
        onOpenedChanged: {
          selectedIndex = 0
          if (opened) forceActiveFocus()
          else keys.forceActiveFocus()
        }
        Keys.onPressed: function(event) { handleKey(event); event.accepted = true }
        onCanceled: root.asked = null
        onConfirmed: { var does = root.asked; root.asked = null; root.carryOut(does) }
      }
    }
  }

  component Words: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
    wrapMode: Text.Wrap
  }

  component MenuRow: CursorSurface {
    id: item
    property int index
    property var row
    readonly property bool acts: index >= 0 && root.acts(row)
    readonly property color levelColor: row.level === "red" ? root.urgent : row.level === "amber" ? Commons.Color.warning : root.foreground

    width: parent.width
    hasCursor: acts && root.cursorActive && root.cursor === index
    foreground: root.foreground
    // A row that asks for what this panel does not know is grey.
    opacity: row.unknown || (acts && root.waits(row)) ? 0.45 : 1
    implicitHeight: row.line ? Style.space(13) : cells.implicitHeight + Style.space(10)

    MouseArea {
      anchors.fill: parent
      enabled: item.acts
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onPositionChanged: function(mouse) { if (pointer.moved(this, mouse)) root.pointAt(item.index) }
      onPressed: root.pointAt(item.index)
      onClicked: root.activate()
    }

    PanelSeparator {
      visible: item.row.line === true
      foreground: root.foreground
      anchors.verticalCenter: parent.verticalCenter
      x: cells.x
      width: parent.width - x
    }

    RowLayout {
      id: cells
      visible: !item.row.line
      anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
      anchors.leftMargin: Style.space(8) + item.row.depth * Style.space(16)
      anchors.rightMargin: Style.space(10)
      spacing: Style.space(8)

      Words {
        Layout.preferredWidth: Style.space(16)
        Layout.alignment: Qt.AlignTop
        text: root.glyph(item.row.icon) || root.glyph(item.row.level)
        color: item.levelColor
        font.pixelSize: Style.font.icon
      }
      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.space(1)
        Words {
          Layout.fillWidth: true
          text: item.row.title || ""
          color: item.levelColor
        }
        Words {
          Layout.fillWidth: true
          visible: text !== ""
          text: item.row.detail || ""
          color: root.dim
          font.pixelSize: Style.font.caption
        }
        Words {
          Layout.fillWidth: true
          Layout.topMargin: Style.space(6)
          visible: text !== ""
          text: item.row.body || ""
        }
      }
      // A switch where a click changes it, and a tick where none does.
      ToggleSwitch {
        visible: item.acts && typeof item.row.checked === "boolean"
        interactive: false
        checked: item.row.checked === true
        foreground: root.foreground
      }
      Words {
        visible: text !== ""
        text: item.row.opens ? (item.row.isOpen ? "⌄" : Commons.I18n.rightToLeft ? "‹" : "›") : !item.acts && item.row.checked ? "✓" : ""
        color: root.dim
        font.pixelSize: Style.font.heading
      }
    }
  }
}

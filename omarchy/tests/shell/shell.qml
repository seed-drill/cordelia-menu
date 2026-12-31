import QtQuick
import Quickshell
import Quickshell.Io

// Draws the panel (Panel.qml, with its own parts) with stand-ins for the
// Omarchy shell's parts, clicks each row, and writes down as text what was
// drawn and what was run. Every program that it runs is a stand-in too
// (run.sh). It reads the words from the items that are drawn, and not from
// the rows that they are drawn from.
ShellRoot {
  id: shell

  readonly property string work: Quickshell.env("WORK")
  property var cases: Quickshell.env("CASES").split(" ")
  property string name: ""
  property var panel: null
  property var service: null
  property var steps: null
  property string out: ""

  FloatingWindow {
    implicitWidth: 420
    implicitHeight: 700
    Item { id: host; anchors.fill: parent }
  }
  Component { id: file; FileView { blockLoading: true; blockWrites: true; printErrors: false } }

  // A case waits with `yield`, and goes on at the next tick.
  Timer {
    interval: 5
    running: true
    repeat: true
    onTriggered: {
      if (shell.steps === null) return shell.next()
      if (shell.steps.next().done) shell.finish()
    }
  }

  function next() {
    if (cases.length === 0) return Qt.quit()
    name = cases[0]
    cases = cases.slice(1)
    out = ""
    var made = Qt.createComponent("file://" + Quickshell.env("PLUGIN") + "/Panel.qml")
    if (made.status !== Component.Ready) { console.log(made.errorString()); return Qt.quit() }
    panel = made.createObject(host, { settings: { command: work + "/" + name + "/cordelia", refreshIntervalSec: 600 } })
    service = found(panel, function(item) { return item.cli !== undefined })
    steps = (shell[name.replace(/-/g, "_")] || saved)()
  }

  function finish() {
    file.createObject(shell, { path: work + "/" + name + ".txt" }).setText(out)
    panel.destroy()
    steps = null
  }

  function say(line) { out += line + "\n" }

  // ── What is drawn ─────────────────────────────────────────────────────

  function found(item, is) {
    if (is(item)) return item
    for (var i = 0; i < item.children.length; i++) {
      var one = found(item.children[i], is)
      if (one !== null) return one
    }
    return null
  }

  function all(item, is) {
    if (!item.visible) return []
    var out = is(item) ? [item] : []
    for (var i = 0; i < item.children.length; i++) out = out.concat(all(item.children[i], is))
    return out
  }

  function words(item) {
    return all(item, function(one) { return one.textFormat !== undefined && one.text !== "" }).map(function(one) {
      if (one.textFormat !== Text.PlainText) say("NOT PLAIN TEXT: " + one.text)
      return one
    })
  }

  function rowItems() { return all(panel, function(item) { return item.row !== undefined && item.levelColor !== undefined }) }

  function glyphName(text) {
    return ["red", "amber", "messages", "memory", "channel", "mark"].filter(function(name) { return panel.glyph(name) === text })[0]
  }

  function draw(item) {
    if (item.row.line) return say(pad(item) + "----")
    var texts = words(item)
    var glyph = glyphName(texts[0].text)
    if (glyph) texts = texts.slice(1)
    var end = texts[texts.length - 1].text
    if (/^[⌄›✓]$/.test(end)) texts = texts.slice(0, -1)
    else end = ""
    var knob = all(item, function(one) { return one.checked !== undefined })[0]
    var said = [knob ? (knob.checked ? "[x]" : "[ ]") : "", end, texts[0].text]
    if (glyph) said.push("(" + glyph + ")")
    if (Qt.colorEqual(texts[0].color, panel.urgent)) said.push("{red}")
    if (Qt.colorEqual(texts[0].color, "#c4a35a")) said.push("{amber}")
    if (item.opacity < 1) said.push("{grey}")
    say(pad(item) + said.filter(function(one) { return one !== "" }).join(" "))
    texts.slice(1).forEach(function(one) {
      one.text.split("\n").forEach(function(line) { say(pad(item) + "      " + line) })
    })
  }

  function pad(item) { return "  ".repeat(item.row.depth) }

  // The bar's icon and its tip, and each row that is drawn.
  function drawAll() {
    var button = found(panel, function(item) { return item.tooltipText !== undefined })
    var mark = found(button, function(item) { return item.place !== undefined })
    var where = { ring: "on the ring", middle: "in the middle", empty: "empty" }[mark.place]
    var colour = mark.place === "empty" ? "" : ", " + (Qt.colorEqual(mark.dot, panel.urgent) ? "red" : Qt.colorEqual(mark.dot, "#c4a35a") ? "amber" : "mint")
    say("icon: the dot " + where + colour + (mark.sign === "syncing" ? ", going round" : "")
      + (Qt.colorEqual(mark.ring, panel.barForeground) ? "" : ", dimmed"))
    say("tip:  " + button.tooltipText)
    rowItems().forEach(draw)
  }

  // ── What a click does ─────────────────────────────────────────────────

  // What was run so far, one line for each.
  function lines() {
    var ran = file.createObject(shell, { path: work + "/ran" })
    var text = ran.text()
    ran.destroy()
    return text.split("\n").slice(0, -1)
  }

  function asking() {
    return service.resources.some(function(one) { return one.command !== undefined && one.running })
  }

  // Nothing that the service asked or started runs any more.
  function* settled() {
    yield
    while (asking()) yield
    yield
  }

  // Clicks the row under the cursor, and says what was run for it.
  function* clicked(indent) {
    var before = lines().length
    var path = panel.openRows, key = panel.cursorKey
    var row = panel.rows[panel.cursor]
    panel.activate()
    yield* settled()
    var dialog = found(panel, function(item) { return item.confirmText !== undefined })
    if (dialog.opened) {
      say(indent + "?? " + dialog.message.replace("\n\n", " | ") + " | " + (dialog.selectedIndex === 0 ? ">Cancel< " : "Cancel ") + dialog.confirmText)
      dialog.canceled()
      yield* settled()
      if (lines().length !== before) say("RUN WITH NO YES")
      panel.activate()
      yield
      dialog.confirmed()
    }
    if (service.messages !== null && row.does && row.does.messages) {
      say(indent + "-> the messages, in the panel")
      service.messages = null
    } else {
      for (var i = 0; lines().length === before && i < 100; i++) yield
      if (row.does.terminal) for (i = 0; !/\bcordelia\b/.test(lines()[before]) && i < 100; i++) yield
      lines().slice(before).forEach(function(line) { say(indent + "-> " + line) })
    }
    yield* settled()
    if (!panel.opened) {
      say(indent + "   and the panel closes")
      panel.open()
      panel.openRows = path
    }
    point(key)
  }

  function point(key) {
    var at = panel.rows.findIndex(function(row) { return row.key === key })
    if (at < 0) say("THE ROW IS GONE: " + key)
    else panel.pointAt(at)
  }

  // Draws and clicks every row, and opens each that holds others.
  function* walk() {
    for (var i = 0; i < panel.rows.length; i++) {
      var item = rowItems().filter(function(one) { return one.index === i })[0]
      draw(item)
      if (!item.acts) continue
      panel.pointAt(i)
      if (item.row.opens) {
        if (!item.row.isOpen) panel.activate()
        yield
      } else {
        yield* clicked("  ".repeat(item.row.depth) + "      ")
      }
      i = panel.cursor
    }
  }

  // ── The cases ─────────────────────────────────────────────────────────

  function* opened() {
    panel.open()
    yield* settled()
  }

  // A saved menu: how it is first drawn, and then each row with what it does.
  function* saved() {
    yield* opened()
    drawAll()
    if (panel.rows.length > 0) say("\n==== each row, opened and clicked")
    yield* walk()
  }

  // From here on `cordelia` gives another answer (cases/, `$turn`).
  function turn(number) { file.createObject(shell, { path: work + "/" + name + "/turn" }).setText(String(number)) }

  function* asks() {
    service.refresh()
    yield* settled()
  }

  function* wait(until, millis) {
    var end = Date.now() + millis
    while (!until() && Date.now() < end) yield
  }

  function title(words) { return panel.rows.findIndex(function(row) { return row.title === words }) }

  // Points at the row with this title and clicks it, with no wait after it.
  function click(words) {
    panel.pointAt(title(words))
    panel.activate()
  }

  function ranSince(before) { lines().slice(before).forEach(function(line) { say("-> " + line) }) }

  function head() { rowItems().slice(0, 4).forEach(draw) }

  // No answer at all, and no last menu to keep.
  function* no_answer() { yield* saved() }

  // `cordelia` is older than its `menu`, or is not there: one row, and a page.
  function* old_command() { yield* saved() }
  function* no_command() {
    service.settings = { command: work + "/nothing/here" }
    yield* saved()
  }

  function* slow_answer() {
    yield* opened()
    for (var i = 1; i < 4; i++) {
      turn(i)
      var from = Date.now()
      say("==== asked again: " + (i < 3 ? "no answer comes" : "it answers"))
      yield* asks()
      say(Date.now() - from < 3500 ? "the panel waited no longer than 2 seconds" : "IT WAITED " + (Date.now() - from))
      drawAll()
    }
  }

  function* junk() {
    yield* opened()
    drawAll()
    for (var i = 1; i < 7; i++) {
      say("====")
      turn(i)
      yield* asks()
      drawAll()
    }
  }

  // Each row that is grey is clicked too, by its place and by the cursor.
  function* not_allowed() {
    yield* saved()
    var before = lines().length
    for (var i = 0; i < panel.rows.length; i++) {
      if (!panel.rows[i].unknown) continue
      panel.pointAt(i)
      panel.activate()
      yield
    }
    yield* settled()
    say(lines().length === before && panel.asked === null && panel.opened ? "\nnothing was run for a grey row" : "\nRUN FOR A GREY ROW")
    ranSince(before)
  }

  // What the command printed is said, up to its first empty line.
  function* refused() {
    yield* opened()
    for (var i = 0; i < 2; i++) {
      click("Memory syncs for 1 folder")
      yield
      click("Sync memory on this device")
      yield* settled()
      head()
      panel.close()
      yield
      panel.open()
      yield* settled()
      say("==== closed and opened again")
      head()
      // And now one that is done.
      service.settings = { command: work + "/synced/cordelia" }
    }
  }

  // The panel waits for as long as a command takes, and runs no other beside it.
  function* long_command() {
    yield* opened()
    var before = lines().length
    click("Memory syncs for 1 folder")
    yield
    click("Sync memory on this device")
    yield* wait(function() { return lines().length > before }, 2000)
    yield
    head()
    say("==== clicked again, closed and opened again")
    click("Sync memory on this device")
    panel.close()
    yield
    panel.open()
    yield* wait(function() { return false }, 500)
    head()
    yield* wait(function() { return !service.working }, 10000)
    yield* settled()
    say("==== done")
    head()
    say(lines().length === before + 1 ? "it ran once" : "IT RAN AGAIN")
  }

  // The keys alone: down past what does nothing, forward into a list and back.
  function* keys() {
    yield* opened()
    var catcher = found(panel, function(item) { return item.moveRequested !== undefined })
    var dialog = found(panel, function(item) { return item.confirmText !== undefined })
    var pressed = [["down", 0, 1], ["down", 0, 1], ["up", 0, -1], ["up", 0, -1], ["forward", 1, 0], ["forward", 1, 0], ["down", 0, 1],
      ["down", 0, 1], ["return"], ["down", 0, 1], ["down", 0, 1], ["forward", 1, 0], ["down", 0, 1], ["back", -1, 0], ["back", -1, 0], ["down", 0, 1], ["escape"]]
    for (var i = 0; i < pressed.length; i++) {
      var key = pressed[i]
      if (key[0] === "escape") catcher.closeRequested()
      else if (key[0] === "return") catcher.activateRequested(0)
      else catcher.moveRequested(key[1], key[2])
      yield
      var at = rowItems().filter(function(item) { return item.hasCursor })
      say(key[0] + ": " + (panel.opened ? at.map(function(item) { return item.row.title + (item.row.isOpen ? " (open)" : "") }).join(" AND ") || "no row" : "the panel closes"))
      if (dialog.opened) { say("  asks: " + dialog.message.split("\n")[0]); dialog.canceled(); yield }
    }
  }

  // A list stays open, and the cursor stays in it, where the counts change.
  function* stays_open() {
    yield* opened()
    click("Memory syncs for 1 folder")
    yield
    click("5 other folders do not sync")
    yield
    click("~/work/site")
    yield
    found(panel, function(item) { return item.confirmText !== undefined }).confirmed()
    yield* settled()
    rowItems().filter(function(item) { return item.row.title && item.row.depth < 2 }).forEach(draw)
    say("the cursor: " + rowItems().filter(function(item) { return item.hasCursor }).map(function(item) { return item.row.title }).join())
  }

  function marks() { return panel.rows.filter(function(row) { return row.title === "Mark as read" }) }

  function* messages() {
    yield* opened()
    click("No new messages")
    yield* settled()
    rowItems().forEach(draw)
    for (var i = 0; i < 3; i++) {
      var before = lines().length
      var at = panel.rows.indexOf(marks()[i === 0 ? 0 : i - 1])
      say("==== marked")
      panel.pointAt(at)
      panel.activate()
      yield* settled()
      ranSince(before)
      head()
      say(marks().length + " can be marked")
    }
    say("==== back")
    click("Back to the menu")
    yield
    head()
  }

  function* messages_refused() {
    yield* opened()
    click("No new messages")
    yield* settled()
    rowItems().forEach(draw)
  }

  function* messages_not_read() {
    for (var i = 0; i < 4; i++) {
      turn(i)
      yield* opened()
      click("No new messages")
      yield* settled()
      say("==== " + rowItems().length + " rows and lines")
      if (i < 3) rowItems().forEach(draw)
      else rowItems().slice(-4).forEach(draw)
      panel.close()
      yield
    }
  }
}

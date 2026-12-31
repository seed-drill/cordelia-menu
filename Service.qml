import QtQuick
import Quickshell
import Quickshell.Io
import "Menu.js" as Menu

// Asks `cordelia` for the menu, and carries out what a click asks for. Every
// command is a list of words, and no shell reads one of them.
Item {
  id: root

  property var settings: ({})
  readonly property string cli: String(settings.command || "").trim() || Quickshell.env("HOME") + "/.cordelia/bin/cordelia"

  // The last menu that came, and whether the last asking had no answer.
  property var menu: null
  property bool noAnswer: false
  property bool askAgain: false
  // A click's command runs. It has no limit: `sync map` can take 210 seconds.
  readonly property bool working: work.running
  // What the last click's command said, and whether it failed.
  property string said: ""
  property bool failed: false
  // The rows of the person's messages, or null where nobody looks at them.
  property var messages: null
  // The message of the last mark, and why the node refused that mark.
  property string marked: ""
  property string refusal: ""

  // An asking that is under way can be from before a change, so another follows it.
  function refresh() {
    askAgain = menuAsk.running
    if (askAgain) return
    menuAsk.ended = false
    menuAsk.running = true
  }

  function readMenu(code, printed) {
    // 2 is what a `cordelia` with no such command exits with, and 127 stands
    // here for one that is not there.
    var answer = code === 0 ? Menu.read(printed) : code === 2 || code === 127 ? Menu.NO_COMMAND : null
    noAnswer = answer === null
    if (answer !== null && JSON.stringify(answer) !== JSON.stringify(menu)) menu = answer
    if (askAgain) Qt.callLater(refresh)
  }

  // It asks as the person opens the messages, and after a mark, and on no timer.
  function readMessages() {
    if (messages === null) messages = [{ title: "Asking for your messages" }]
    messageAsk.running = true
  }

  function carryOut(does) {
    if (does.run) start([cli].concat(does.run))
    else if (does.mark) start([cli, "msg", "mark", does.mark])
    else if (does.start) start(["systemctl", "--user", "start", "cordelia"])
    else if (does.open) Quickshell.execDetached(["omarchy-launch-editor", does.open])
    else if (does.page) Quickshell.execDetached(["omarchy-launch-browser", does.page])
    // The script is fixed, and holds the window open. The words are its arguments.
    else if (does.terminal) Quickshell.execDetached(["omarchy-launch-terminal", "bash", "-c",
      "\"$@\"; echo; read -r -p 'Press Enter to close. ' _", "cordelia", cli].concat(does.terminal))
    else if (does.copy) {
      Quickshell.execDetached(["wl-copy", "--", does.copy])
      say("Copied: " + does.copy, false)
    }
  }

  function start(command) {
    if (work.running) return
    say("", false)
    marked = command[2] === "mark" ? command[3] : ""
    work.ended = false
    work.command = command
    work.stdinEnabled = true
    work.running = true
  }

  function finish(code) {
    var printed = Menu.firstPart(code === 0 ? workOut.text : workErr.text)
    refusal = code === 0 ? "" : printed || "The command failed"
    // Why a mark was refused is said only where the message is still there: it
    // can have been read on another device.
    if (marked === "" || code === 0) say(refusal || printed, code !== 0)
    if (messages !== null) readMessages()
    refresh()
  }

  function say(words, isFailure) {
    said = words
    failed = isFailure
  }

  Component.onCompleted: refresh()

  Timer {
    interval: Math.max(5, Math.min(600, parseInt(root.settings.refreshIntervalSec, 10) || 10)) * 1000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  // An answer that has not come in 2 seconds is none.
  Timer {
    interval: 2000
    running: menuAsk.running
    onTriggered: menuAsk.signal(9)
  }

  // A program that cannot be started never exits: it only stops running.
  Process {
    id: menuAsk
    property bool ended: false
    command: [root.cli, "menu", "--json"]
    stdout: StdioCollector { id: menuOut }
    onExited: function(code, status) { ended = true; root.readMenu(status === 0 ? code : -1, menuOut.text) }
    onRunningChanged: if (!running && !ended) root.readMenu(127, "")
  }

  Process {
    id: messageAsk
    command: [root.cli, "msg", "log", "--json"]
    stdout: StdioCollector { id: messageOut }
    stderr: StdioCollector { id: messageErr }
    onExited: function(code) {
      if (root.messages === null) return
      root.messages = code === 0 ? Menu.messages(messageOut.text)
        : [{ title: Menu.firstPart(messageErr.text) || "Cordelia did not give your messages" }]
      if (root.refusal !== "" && root.messages.some(function(row) { return row.mine && row.mine.mark === root.marked }))
        root.say(root.refusal, true)
      root.refusal = ""
    }
  }

  // Its input ends as it starts, so a command that waits for some does not wait.
  Process {
    id: work
    property bool ended: false
    onStarted: stdinEnabled = false
    stdout: StdioCollector { id: workOut }
    stderr: StdioCollector { id: workErr }
    onExited: function(code) { ended = true; root.finish(code) }
    onRunningChanged: if (!running && !ended) root.finish(127)
  }
}

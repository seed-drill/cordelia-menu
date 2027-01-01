.pragma library

// What the panel makes of an answer of `cordelia menu --json`. The form is the
// node's (channels-api, section 3.22): the panel draws it, and works nothing
// out. Every text in it is plain text, and other people choose some of them.

var INSTALL_PAGE = "https://seeddrill.ai/install"
var ICONS = ["red", "amber", "message", "syncing", "offline", "stopped", "synced"]
var ROW_ICONS = ["messages", "memory", "channel"]
// The most messages that the panel draws, as many as a list of the menu has.
var MOST = 50

// The closed lists of what a click may do. A row that asks for anything else
// does nothing. `<folder>` and `<name>` stand for a word that the node puts in.
var RUN = ["sync claude", "sync off"]
var RUN_AFTER_A_YES = ["sync home on", "sync home off", "sync map <folder>", "sync map <folder> <name>",
  "sync unmap <folder>"]
var TERMINAL = ["msg log", "status", "sync status", "devices", "peers", "shared list"]
var CONFLICT_COPY = /^\/([^\/\x00-\x1f]+\/)*memory\/[^\/\x00-\x1f]*\.conflict-[0-9a-f]{8}(-[0-9]*)?(\.[^\/\x00-\x1f]*)?$/i

// The panel's own menus: where there is no command to ask, or one that this
// panel cannot follow. A click of the panel's own is in `mine`, and never in
// `do`, so no answer can ask for one.
var NO_COMMAND = {
  icon: "stopped", tip: "Install or update Cordelia", own: true,
  rows: [{ title: "Install or update Cordelia", detail: "This panel needs v0.2.0-beta.2 or later. Opens seeddrill.ai/install",
    mine: { page: INSTALL_PAGE } }]
}
var TOO_OLD = {
  icon: "amber", tip: "This panel is too old for your Cordelia", own: true,
  rows: [{ title: "This panel is too old for your Cordelia", detail: "Run omarchy plugin update seeddrill.cordelia", level: "amber" }]
}

function text(value) { return typeof value === "string" ? value : "" }
function isObject(value) { return value !== null && typeof value === "object" && !Array.isArray(value) }
function list(value) { return Array.isArray(value) ? value.filter(isObject) : [] }
function fields(value) { return Object.keys(value).sort().join(" ") }

function parsed(said) {
  try {
    var answer = JSON.parse(said)
    return isObject(answer) && typeof answer.schema === "number" ? answer : null
  } catch (e) {
    return null
  }
}

// The menu in an answer, or null where there is none in it.
function read(said) {
  var answer = parsed(said)
  if (answer === null) return null
  if (answer.schema > 1) return TOO_OLD
  if (!Array.isArray(answer.rows)) return null
  return { icon: ICONS.indexOf(answer.icon) >= 0 ? answer.icon : "amber", tip: text(answer.tip), rows: list(answer.rows) }
}

// ── What a click does ───────────────────────────────────────────────────

function isIn(commands, words) {
  return Array.isArray(words) && commands.some(function(command) {
    var takes = command.split(" ")
    return takes.length === words.length && takes.every(function(word, i) {
      var given = text(words[i])
      if (word === "<folder>") return given.charAt(0) === "/"
      if (word === "<name>") return /^[^-~]/.test(given)
      return given === word
    })
  })
}

function isAsk(ask) {
  return isObject(ask) && fields(ask) === "detail question yes"
    && [ask.question, ask.detail, ask.yes].every(function(words) { return typeof words === "string" })
}

// The `do` of a row where the panel knows all of it and the lists allow it,
// and null where not.
function allowed(does) {
  if (!isObject(does)) return null
  var ok = false
  switch (fields(does)) {
    case "run": ok = isIn(RUN, does.run); break
    case "ask run": ok = isAsk(does.ask) && isIn(RUN.concat(RUN_AFTER_A_YES), does.run); break
    case "terminal": ok = isIn(TERMINAL, does.terminal); break
    // A line feed in a command would run it as it is pasted.
    case "copy": ok = /^[^\x00-\x1f\x7f]+$/.test(text(does.copy)); break
    case "open": ok = CONFLICT_COPY.test(text(does.open)) && !/\/\.\.?\//.test(does.open); break
    case "start": ok = does.start === true; break
    case "messages": ok = does.messages === true; break
  }
  return ok ? does : null
}

// ── The rows, as they are drawn ─────────────────────────────────────────

function opens(row) { return row !== undefined && list(row.rows).length > 0 }

// `rows` as one list, with what the open rows hold beneath each. `open` names
// one row at each depth: its title, and its place from the end of its list.
function drawn(rows, open, own, depth) {
  var out = [], met = {}
  depth = depth || 0
  rows.forEach(function(row, i) {
    var title = text(row.title)
    if (row.line === true) out.push({ depth: depth, line: true })
    if (row.line === true || title === "") return
    met[title] = (met[title] || 0) + 1
    var holds = depth < 2 && opens(row)
    var does = holds ? null : own ? row.mine || null : allowed(row.do)
    var at = open[depth]
    var isOpen = holds && at !== undefined && at.title === title && at.back === rows.length - i
    out.push({
      key: [own ? "own" : "node", depth, met[title], title].join(" "),
      depth: depth, title: title, detail: text(row.detail), body: own ? text(row.body) : "",
      level: row.level === "red" || row.level === "amber" ? row.level : "",
      icon: own || ROW_ICONS.indexOf(row.icon) >= 0 ? text(row.icon) : "", checked: typeof row.checked === "boolean" ? row.checked : null,
      does: does, unknown: !holds && !own && row.do !== undefined && does === null,
      opens: holds, isOpen: isOpen, back: rows.length - i
    })
    if (isOpen) out = out.concat(drawn(list(row.rows), open, own, depth + 1))
  })
  return out
}

// What stays open in a new answer. A row has no name of its own, and its title
// can hold a count: where no row has the title, it is the one in the same
// place, counted from the end, since what is new comes first.
function follow(rows, open) {
  var out = []
  open.every(function(was) {
    var at = rows.findIndex(function(row) { return opens(row) && row.title === was.title })
    if (at < 0) at = rows.length - was.back
    if (!opens(rows[at])) return false
    out.push({ title: rows[at].title, back: rows.length - at })
    rows = list(rows[at].rows)
    return true
  })
  return out
}

// What a command printed, up to its first empty line.
function firstPart(said) { return said.trim().split(/\n[ \t\r]*\n/)[0] }

// ── The person's messages (channels-api, section 3.20) ──────────────────

// The rows for an answer of `cordelia msg log --json`: who a message is from,
// the node's sentence on whose it is, and its text, all as they come. The
// answer has text of other people: nothing of it is ever run or opened.
function messages(said) {
  var answer = parsed(said)
  if (answer === null) return [{ title: "Cordelia's answer could not be read" }]
  if (answer.schema > 1) return TOO_OLD.rows
  var out = []
  list((answer.own || {}).threads).forEach(function(thread) {
    list(thread.messages).forEach(function(m) {
      var device = isObject(m.device) ? text(m.device.label) || text(m.device.fingerprint) : "this device"
      out.push(message(m, text(m.from) === "" ? "A message" : m.from + " to " + (text(m.to) || "every agent"), "From " + device))
    })
  })
  list((answer.shared || {}).channels).forEach(function(channel) {
    list(channel.messages).forEach(function(m) { out.push(message(m, text(channel.name), "From " + text(m.sender))) })
  })
  var more = out.length - MOST
  var rows = out.length === 0 ? [{ title: "No new messages" }] : []
  out.slice(0, MOST).forEach(function(both) { rows = rows.concat(both, { line: true }) })
  if (more > 0) rows.push({ title: more === 1 ? "1 more message" : more + " more messages" })
  return rows.concat({ title: "Open the log in a terminal", mine: { terminal: ["msg", "log"] } })
}

// The text is drawn by itself, so nothing that a sender writes stands among the
// panel's own words.
function message(m, title, from) {
  var sent = new Date(text(m.at))
  var when = isNaN(sent.getTime()) ? "" : ", " + sent.toLocaleString(Qt.locale("en_GB"), "d MMMM, HH:mm")
  var says = [from + when + "." + (m.asks === true ? " It asks for an answer." : ""), text(m.about)]
  if (m.held_back === true) says.push("This device keeps its text back.")
  if (text(m.link) !== "") says.push("The sender's link: " + m.link)
  var rows = [{ title: title, icon: "messages", detail: says.join("\n"), body: text(m.body) }]
  if (/^([0-9a-f]{64}\/)?[0-9a-f]{32}$/.test(text(m.mark))) rows.push({ title: "Mark as read", icon: "mark", mine: { mark: m.mark } })
  return rows
}

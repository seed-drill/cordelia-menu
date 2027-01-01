// What Cordelia gives a person's display, and what the window asks it for.
//
// A display is a program that shows a person their messages and is not a
// terminal (cordelia-node, decision 2026-12-26 (a display); its form is in
// docs/specs/channels-api.md, 3.20, as of v0.2.0-beta.2). A person turns it
// on once, at a terminal, with a yes: `cordelia msg display on`. While it is
// on, the window runs two commands, and no other:
//
// - `cordelia msg log --json` gives each message that no person has read, of
//   a shared channel too, with its text. It marks nothing.
// - `cordelia msg mark <value>` marks one message as read by the person. The
//   value is the `mark` that the read gave with that message, whole.
// - `cordelia msg log --read --json` gives the messages that the person has
//   read and that this device still holds, with their text, and only those.
//   The window runs it when the person opens the list of what they have read,
//   and not before: most of the time a person wants what is new.
//
// The window asks the node nothing itself: the commands do. So the switch is
// Cordelia's own, it is the node that refuses while the display is off, and
// the log says how many messages a display marked.
//
// From the read the window takes the shared channels' messages, and for a
// message between the person's own agents the value that marks it. The text
// of those it still reads from `cordelia msg log` with no terminal, as before.
//
// Nothing here touches AppKit.

import Foundation

/// The form of the read that this menu knows (`schema`). A higher number means that a field went
/// away or came to mean something else: the window then shows no text, and says that it is too old.
let DISPLAY_SCHEMA = 1

/// What the window runs for the read, and to turn the display off. Turning it on is the person's,
/// at a terminal.
let DISPLAY_READ = ["msg", "log", "--json"]
/// The same for what the person has read, and only that.
let DISPLAY_READ_ALSO = ["msg", "log", "--read", "--json"]
let DISPLAY_ON = ["msg", "display", "on"]
let DISPLAY_OFF = ["msg", "display", "off"]

/// What the window runs to mark one message. nil for a value that is not in the form that the read
/// gives: a message's ID, or a channel's ID and a message's ID, in hex.
func displayMark(_ value: String) -> [String]? {
    isMarkValue(value) ? ["msg", "mark", value] : nil
}

private let MARK_VALUE = try! NSRegularExpression(pattern: #"^(?:[0-9a-f]{64}/)?[0-9a-f]{32}$"#)

func isMarkValue(_ value: String) -> Bool {
    MARK_VALUE.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) != nil
}

/// One message of a shared channel, as the read gives it.
struct ShownMessage {
    var id = ""
    /// The sender in the node's fixed form.
    var sender = ""
    /// The name that the repository's list has for the sender, where the person gave it none.
    var listLabel = ""
    /// "other" for another person's device, "own" for another device of the person's, "this"
    /// for this device.
    var kind = ""
    var agoSecs = 0
    /// When it was sent, by the log's reckoning.
    var at: Date? = nil
    var asks = false
    var link = ""
    var body = ""
    /// The value that marks it. nil where it has none.
    var mark: String? = nil
}

struct ShownChannel {
    var name = ""
    var messages: [ShownMessage] = []
}

/// One message between the person's own agents, as the read gives it. The window takes these
/// from the read only for what the person has read: what waits, it reads from the log's lines.
struct ShownOwn {
    var id = ""
    var from = ""
    /// "" for every agent.
    var to = ""
    /// The sending device's label. "" for this device.
    var device = ""
    var agoSecs = 0
    var at: Date? = nil
    var asks = false
    var link = ""
    /// nil where the read gives no text: a message that is kept back, or that a removed device wrote.
    var body: String? = nil
    /// Where an agent read it: "here", or a device's label.
    var readBy: [String] = []
}

/// The read, as far as the window uses it.
struct DisplayRead {
    /// The shared channels that this device holds, each with the messages that no person has
    /// read here.
    var channels: [ShownChannel] = []
    /// The value that marks a message between the person's own agents, by the message's ID.
    var ownMarks: [String: String] = [:]
    /// The messages between the person's own agents, in the order that the read has them.
    var own: [ShownOwn] = []
    /// The read is of a later form than this menu knows. It then holds nothing else.
    var tooNew = false
}

/// What `cordelia msg log --json` printed, read. nil for anything that is not that.
func parseDisplayRead(_ data: Data) -> DisplayRead? {
    guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
    func number(_ value: Any?) -> Double? {
        guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue
    }
    func truth(_ value: Any?) -> Bool {
        (value as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() && $0.boolValue } ?? false
    }
    guard let schema = number(top["schema"]) else { return nil }
    var read = DisplayRead()
    if Int(schema) > DISPLAY_SCHEMA {
        read.tooNew = true
        return read
    }
    let stamps = ISO8601DateFormatter()
    let shared = top["shared"] as? [String: Any] ?? [:]
    for case let channel as [String: Any] in shared["channels"] as? [Any] ?? [] {
        var shown = ShownChannel(name: channel["name"] as? String ?? "")
        for case let message as [String: Any] in channel["messages"] as? [Any] ?? [] {
            var m = ShownMessage()
            m.id = message["id"] as? String ?? ""
            m.sender = message["sender"] as? String ?? ""
            m.listLabel = message["list_label"] as? String ?? ""
            m.kind = message["kind"] as? String ?? ""
            m.agoSecs = max(0, Int(number(message["ago_secs"]) ?? 0))
            m.at = (message["at"] as? String).flatMap { stamps.date(from: $0) }
            m.asks = truth(message["asks"])
            m.link = message["link"] as? String ?? ""
            m.body = message["body"] as? String ?? ""
            m.mark = (message["mark"] as? String).flatMap { isMarkValue($0) ? $0 : nil }
            shown.messages.append(m)
        }
        read.channels.append(shown)
    }
    let own = top["own"] as? [String: Any] ?? [:]
    for case let thread as [String: Any] in own["threads"] as? [Any] ?? [] {
        for case let message as [String: Any] in thread["messages"] as? [Any] ?? [] {
            guard let id = message["id"] as? String else { continue }
            if let mark = message["mark"] as? String, isMarkValue(mark) { read.ownMarks[id] = mark }
            var m = ShownOwn(id: id)
            m.from = message["from"] as? String ?? ""
            m.to = message["to"] as? String ?? ""
            m.device = (message["device"] as? [String: Any])?["label"] as? String ?? ""
            m.agoSecs = max(0, Int(number(message["ago_secs"]) ?? 0))
            m.at = (message["at"] as? String).flatMap { stamps.date(from: $0) }
            m.asks = truth(message["asks"])
            m.link = message["link"] as? String ?? ""
            m.body = message["body"] as? String
            m.readBy = (message["read_on"] as? [Any] ?? []).compactMap { $0 as? String } + (truth(message["read_here"]) ? ["here"] : [])
            read.own.append(m)
        }
    }
    return read
}

/// An age as the command words it (cordelia-node, `indicator::ago`).
func agoSaid(_ secs: Int) -> String {
    switch max(0, secs) {
    case ..<60: return "just now"
    case ..<3600: return "\(secs / 60)m ago"
    case ..<86400: return "\(secs / 3600)h ago"
    default: return "\(secs / 86400)d ago"
    }
}

/// What the window runs, as text, for the tests: for the read, for a mark of each kind, and for
/// the switch. Nothing is run.
func dumpDisplayCommands() -> String {
    func said(_ args: [String]?) -> String { args.map { "cordelia " + $0.joined(separator: " ") } ?? "nothing: the value is not one that the read gives" }
    let message = String(repeating: "3", count: 32)
    let channel = String(repeating: "e7", count: 32)
    return ["the read: " + said(DISPLAY_READ),
            "the read of what the person has read: " + said(DISPLAY_READ_ALSO),
            "a mark, of a message between your own agents: " + said(displayMark(message)),
            "a mark, of a shared channel's message: " + said(displayMark(channel + "/" + message)),
            "a mark, with a value that is cut: " + said(displayMark("3333")),
            "a mark, with a value that holds an option: " + said(displayMark("--config=/tmp/x")),
            "on, at a terminal, by the person: " + said(DISPLAY_ON),
            "off: " + said(DISPLAY_OFF)]
        .joined(separator: "\n") + "\n"
}

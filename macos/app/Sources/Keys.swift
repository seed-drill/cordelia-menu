// The keys of the windows: Copy, Paste and the other commands of a Mac's Edit
// menu, by their usual keys.
//
// A Mac sends Command-C and its like through the items of the app's Edit
// menu. This app has no menu bar of its own, so it had no such menu, and a
// text in a window could be copied from its context menu alone. Here the app
// gets the menu. It is never shown: it is there for its keys.
//
// Each command goes to the view that has the keyboard, and that view decides
// whether it applies. Copy does nothing where no text is selected. Cut, Paste
// and Undo are for a text that can be changed, and do nothing elsewhere.

import AppKit

/// One command of the Edit menu: its name, its key with Command, and what it
/// sends to the view that has the keyboard.
struct WindowKey {
    let title: String
    let key: String
    var shift = false
    let action: String
}

/// The commands, in the order of a Mac's Edit menu.
let WINDOW_KEYS: [WindowKey] = [
    WindowKey(title: "Undo", key: "z", action: "undo:"),
    WindowKey(title: "Redo", key: "z", shift: true, action: "redo:"),
    WindowKey(title: "Cut", key: "x", action: "cut:"),
    WindowKey(title: "Copy", key: "c", action: "copy:"),
    WindowKey(title: "Paste", key: "v", action: "paste:"),
    WindowKey(title: "Select All", key: "a", action: "selectAll:"),
]

/// The app's main menu: an empty menu of the app's own, which a Mac expects
/// first, and Edit with those commands. No item has a target, so each goes to
/// the view that has the keyboard.
func windowKeysMenu() -> NSMenu {
    let main = NSMenu()
    let own = NSMenuItem(title: "Cordelia", action: nil, keyEquivalent: "")
    own.submenu = NSMenu(title: "Cordelia")
    main.addItem(own)

    let edit = NSMenu(title: "Edit")
    for key in WINDOW_KEYS {
        let item = NSMenuItem(title: key.title, action: Selector(key.action), keyEquivalent: key.key)
        item.keyEquivalentModifierMask = key.shift ? [.command, .shift] : [.command]
        edit.addItem(item)
    }
    let holder = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
    holder.submenu = edit
    main.addItem(holder)
    return main
}

/// The keys as text for the tests, read back from the menu that the app is
/// given. No key is pressed.
func dumpWindowKeys() -> String {
    var out = ["The windows' keys, from a menu that is never shown:"]
    for holder in windowKeysMenu().items {
        guard let menu = holder.submenu, !menu.items.isEmpty else { continue }
        out.append(menu.title)
        for item in menu.items {
            let mask = item.keyEquivalentModifierMask
            var keys: [String] = []
            if mask.contains(.control) { keys.append("Control") }
            if mask.contains(.option) { keys.append("Option") }
            if mask.contains(.shift) { keys.append("Shift") }
            if mask.contains(.command) { keys.append("Command") }
            keys.append(item.keyEquivalent.uppercased())
            let sends = item.action.map { NSStringFromSelector($0) } ?? "nothing"
            let to = item.target == nil ? "the view that has the keyboard" : "a target of its own"
            out.append("    \(item.title): \(keys.joined(separator: "-")), sends \(sends) to \(to)")
        }
    }
    return out.joined(separator: "\n") + "\n"
}

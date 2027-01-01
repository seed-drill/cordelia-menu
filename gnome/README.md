# Cordelia for the GNOME top bar (Ubuntu)

The Mac menu, for the top bar of Ubuntu's desktop: a GNOME Shell extension with one icon that says whether memory is in step, and a menu to manage it. It has the Mac menu's rows, in the same order and the same words. [`macos/README.md`](../macos/README.md) says what each row shows.

It is tested on Ubuntu 24.04 (GNOME Shell 46) and Ubuntu 26.04 (GNOME Shell 50), on Wayland. `metadata.json` names those two versions, and GNOME does not load it in another.

## Install

Needs Cordelia `v0.2.0-alpha.9` or later. There is nothing to build, and no package to install.

```bash
git clone https://github.com/seed-drill/cordelia-menu.git ~/cordelia-menu
~/cordelia-menu/gnome/install.sh
```

Then log out and in again: GNOME reads its extensions at login.

To update, `git pull`, run `install.sh` again, and log out and in. To remove it, run `gnome/uninstall.sh`. To switch it off and keep it, use the Extensions app, or `gnome-extensions disable cordelia@seeddrill.ai`.

## What differs from the Mac menu

- **The dot does not go round** while memory syncs. It stands at another place on the ring, so that the shell has nothing to draw again.
- **The second line of a row** says what the Mac menu says when you hover over it. The top bar has no tooltips. A long line is wrapped, not cut.
- **A question names the folder in its text**, not in its title, because GNOME cuts a long title.
- **Show log** follows the systemd journal (`journalctl --user --unit cordelia`), and **Start Cordelia** runs `systemctl --user start cordelia`.
- **No Quit row:** an extension is switched off, not quit.
- **No row for Login Items**, which are part of macOS.
- **No Messages window and no page of messages.** The settings `messages_window` and `messages_markdown` do nothing here. The row opens a terminal.
- **About has no release notes.** The Mac's button shows them in a window. Here they are on the [releases page](https://github.com/seed-drill/cordelia-node/releases).
- **No log of clicks.** Each action shows a notification, as on the Mac.

## What it does not do

These are the Mac menu's rules, and they hold here too.

- It never runs `cordelia msg log` itself, shows no message's text, and marks nothing read. The row opens a terminal, where a person reads.
- It never runs `phrase`, `accept`, `recover`, `add-device` or `devices --clear`. It copies the command, for a person to run at a terminal.
- It does not offer to remove a device.
- It asks before anything new syncs, and Cancel has the focus.
- It runs `stats --json` only when the menu opens, and only beside a running node of the command's own version.

## Settings

The same file as the Mac menu's, with the same keys: `~/.config/cordelia/menubar.json`, with `command` and `never`. See [the Mac menu's settings](../macos/README.md#settings). The file is read again at each refresh and each click.

## Keeping in step with the Mac menu

`TRACKS` at the top of `extension/model.js` is the commit of the Mac menu that this one matches. When `macos/app/Sources` changes:

```bash
git diff <TRACKS>..HEAD -- macos/app/Sources
```

| Here | The Mac menu |
|---|---|
| `extension/model.js` | `Model.swift` |
| `extension/menuTree.js` | `MenuTree.swift` |
| `extension/actions.js` | `Actions.swift` |
| `extension/mark.js` | `Mark.swift` |
| `extension/extension.js` | `App.swift`: draws the rows, with no logic of its own |

If the node comes to give the menu as data (`cordelia menu --json`, seed-drill/cordelia-node#50), `model.js` and `menuTree.js` can go. `extension.js` draws rows, and does not mind who built them.

## Tests

The menu is built as data before it is drawn, so it can be checked without a screen. It needs `gjs`:

```bash
gnome/tests/run.sh
```

There are no fixtures here. The test reads the Mac app's saved statuses and expected menus, in `macos/app/tests`, and builds the same menus. The few words that differ on purpose are listed at the top of `run.sh`. So a change to the Mac menu fails here until it is ported. Four cases are skipped, for what the Mac menu alone has: two about Login Items, and two about its settings for messages.

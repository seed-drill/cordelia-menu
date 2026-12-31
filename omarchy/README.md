# Cordelia for the Omarchy bar

[Cordelia](https://seeddrill.ai/cordelia) keeps your AI agent's memory in sync
across your machines, end-to-end encrypted. This plugin puts it in the
[Omarchy](https://omarchy.org) bar: one icon that says whether anything needs
you, and a panel with the menu.

The menu is Cordelia's own. The panel asks `cordelia menu --json`, draws the
rows that come, and does what a row says. It works nothing out.

## Install

It needs Cordelia `v0.2.0-beta.2` or later. With an older one, or none, the
panel has one row that opens the [install page](https://seeddrill.ai/install).

```bash
omarchy plugin add https://github.com/seed-drill/cordelia-menu.git --enable
```

The icon appears on the right of the bar. Move it with `omarchy bar move
seeddrill.cordelia --before omarchy.agents`.

After you update the plugin, run `omarchy restart shell` if the panel still
shows the old layout.

## The icon

It is Cordelia's mark, a ring and a dot, as in the Mac's menu bar. On the ring,
the dot says that there is nothing for you to do. In the middle, it says that
there is something for you, and its colour says how soon.

| The dot | What it means |
|---|---|
| At rest on the ring | Memory is in sync |
| Going round the ring | Memory syncs now, or the node is busy |
| In the middle, mint | Messages wait for you |
| In the middle, amber | Something to know about |
| In the middle, red | Something to act on now |
| Empty, and the icon dimmed | No relay is connected, sync is off, the node is stopped, or Cordelia is not set up |

With Hyprland's animations off, the dot does not go round.

Point at it to read what it says.

## The panel

- **A row with an arrow** opens its list in place. One list is open at a time,
  and one more inside it.
- **A row with a switch** starts or stops something. Where Cordelia asks first,
  the panel asks, and Cancel is chosen until you choose the other.
- **A tick** says that something is on, where a click does not change it.
- **A grey row** does nothing: this panel does not know what it asks for, or a
  command runs. If it stays grey, update the plugin.
- **What a command says** stands at the top until you close the panel. The
  first sync of a folder can take some minutes. You can close the panel, and
  it goes on.
- **"Cordelia does not answer"** stands at the top when no answer comes in two
  seconds. The last menu stays beneath it.

**Your messages.** The menu says how many wait. A click opens a terminal, where
you read them. To read them in the panel, run `cordelia msg display on` in a
terminal. Then each message has *Mark as read*. The panel marks nothing itself.

| Key | What it does |
|---|---|
| Up, Down, or `k`, `j` | To the next row that does something |
| Right, or `l` | Opens a list |
| Left, or `h` | Closes the list that you are in |
| Enter, Space | Does what the row says |
| `r` | Asks Cordelia again |
| Tab | To the next panel |
| Esc | Closes the panel, or goes back from your messages |

## Settings

In the widget's entry in `~/.config/omarchy/shell.json`, or with
`omarchy bar set seeddrill.cordelia <key> <value>`:

| Key | Default | What |
|---|---|---|
| `refreshIntervalSec` | `10` | How often the panel asks. It also asks as it opens, and after a click |
| `command` | `~/.cordelia/bin/cordelia` | The cordelia binary to use |

## How it works

- `Menu.js` reads an answer. It holds the closed lists of what a click may do,
  so an answer cannot make the panel run anything else.
- `Service.qml` asks `cordelia`, and carries out a click. Each command is a list
  of words, and no shell reads them.
- `Panel.qml` draws the icon and the rows, with Omarchy's own parts. Every text
  is drawn as plain text.

The form of the menu is in Cordelia's
[channels-api, section 3.22](https://github.com/seed-drill/cordelia-node/blob/main/docs/specs/channels-api.md).

**The tests** need `quickshell` and no desktop. `omarchy/tests/run.sh` draws each
saved menu, clicks every row, and compares the words that were drawn and the
commands that were run with `omarchy/tests/expected`.

# Cordelia in your menu bar

[Cordelia](https://seeddrill.ai/cordelia) keeps your AI agents' memory in sync
across your machines, end-to-end encrypted. This repository puts it in your
menu bar: one icon that says whether anything needs you, and a menu to manage
what syncs.

| Your desktop | What you get | Install |
|---|---|---|
| **macOS** 13 or later | A native menu bar app | [below](#on-a-mac), [in full](macos/README.md) |
| **Ubuntu** 24.04 or 26.04 | An extension for the GNOME top bar | [below](#on-ubuntu), [in full](gnome/README.md) |
| **Omarchy** | A panel in the Omarchy bar | [below](#on-omarchy), [in full](omarchy/README.md) |
| **Waybar**, without Omarchy | Text and a tooltip, from `cordelia status --waybar` | nothing to install |

[Install Cordelia](https://seeddrill.ai/install) first.

## What it shows

- **Whether memory is in sync,** and what is waiting to be sent.
- **What needs you:** red for something to act on now, such as a conflict, and
  amber for something to know about, such as a device that was added.
- **Messages for you,** from your own agents or a shared channel.
- **What syncs:** each folder, and a click to stop or start one.
- **Your devices and relays:** which relays are connected, and whether they have
  your latest change.

It holds no state of its own. Everything it shows comes from
the `cordelia` command, and what you change goes through it too. It never asks
for your recovery phrase: the commands that need the phrase ask for it in a
terminal.

## On a Mac

Needs the Xcode command line tools (`xcode-select --install`).

```bash
git clone https://github.com/seed-drill/cordelia-menu.git ~/cordelia-menu
~/cordelia-menu/macos/app/install.sh
```

This builds the app on your Mac, puts it in `~/Applications` and opens it at
every login. To update, run `git pull` in the clone and `install.sh` again.
[More about the Mac menu](macos/README.md).

## On Ubuntu

```bash
git clone https://github.com/seed-drill/cordelia-menu.git ~/cordelia-menu
~/cordelia-menu/gnome/install.sh
```

Then log out and in again: GNOME reads its extensions at login. To update, run
`git pull` in the clone and `install.sh` again, and log out and in.
[More about the Ubuntu menu](gnome/README.md).

## On Omarchy

```bash
omarchy plugin add https://github.com/seed-drill/cordelia-menu.git --enable
```

The icon appears on the right of the bar.
[More about the Omarchy panel](omarchy/README.md).

## Licence

MIT.

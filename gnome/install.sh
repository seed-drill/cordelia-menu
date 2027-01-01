#!/bin/bash
# Puts the extension in your GNOME extensions folder and switches it on. Run it
# again after `git pull` to update. Remove it with ./uninstall.sh.
set -euo pipefail
cd "$(dirname "$0")"
UUID=cordelia@seeddrill.ai
DEST="${XDG_DATA_HOME:-${HOME:?}/.local/share}/gnome-shell/extensions/$UUID"

command -v gnome-extensions > /dev/null || { echo "This needs GNOME Shell." >&2; exit 1; }
rm -rf "$DEST"
mkdir -p "$DEST"
cp extension/* "$DEST/"

# GNOME Shell reads its extensions when you log in. Until then it does not know
# a new one, and `gnome-extensions enable` refuses it, so it is put on the list
# of enabled extensions directly.
if ! gnome-extensions enable "$UUID" 2> /dev/null; then
    list=$(gsettings get org.gnome.shell enabled-extensions)
    case "$list" in
        *"'$UUID'"*) ;;
        "@as []" | "[]") gsettings set org.gnome.shell enabled-extensions "['$UUID']" ;;
        *) gsettings set org.gnome.shell enabled-extensions "${list%]}, '$UUID']" ;;
    esac
fi
echo "Installed in $DEST."
echo "Log out and in again: Cordelia is then in the top bar."

#!/bin/bash
# Switches the extension off and removes it. The node and its data are untouched.
set -euo pipefail
UUID=cordelia@seeddrill.ai
gnome-extensions disable "$UUID" 2> /dev/null || true
rm -rf "${XDG_DATA_HOME:-${HOME:?}/.local/share}/gnome-shell/extensions/$UUID"
echo "Removed. Settings stay in ~/.config/cordelia/menubar.json."

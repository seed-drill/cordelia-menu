menu() { cat "$MENUS/display-on.menu.json"; }
messages() { printf 'The display is off on this device. To turn it on, run cordelia msg display on.\n\nMore.\n' >&2; exit 1; }

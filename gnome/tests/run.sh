#!/bin/bash
# Compares the menu this extension would draw for each of the Mac app's saved
# statuses with the menu the Mac app draws for it. There is one set of fixtures
# and of expected files, in macos/app/tests, so a change to the Mac menu fails
# here until it is ported. Needs gjs, and no GNOME Shell.
set -uo pipefail
cd "$(dirname "$0")"
MAC=../../macos/app/tests
command -v gjs > /dev/null || { echo "gjs is not installed: sudo apt install gjs" >&2; exit 2; }

# What differs on purpose: the name for the computer, the node's log (the
# journal, not a file), and Quit, which an extension does not have.
here() {
    sed -e 's/on This Mac/on This Device/; s/on this Mac/on this device/' \
        -e 's/{-> show-log [^}]*}/{-> show-log}/' \
        -e '/^    Quit Cordelia Menu /,+1d' "$1"
}
# These are about what the Mac menu alone has: macOS Login Items, and the two
# settings that show messages in a window or as a page.
skipped=" agent-off stopped-agent-off messages-markdown messages-window "

fail=0; n=0
check() {   # a case's name, and what was printed for it
    n=$((n + 1))
    if diff -u <(here "$MAC/expected/$1.txt") <(printf '%s\n' "$2") > /dev/null; then
        echo "ok   $1"
    else
        echo "FAIL $1"; diff -u <(here "$MAC/expected/$1.txt") <(printf '%s\n' "$2") | sed 's/^/    /'
        fail=$((fail + 1))
    fi
}
for status in "$MAC"/fixtures/*.status.json; do
    name=$(basename "$status" .status.json)
    case "$skipped" in *" $name "*) echo "skip $name"; continue ;; esac
    extra=(); [ -f "$MAC/fixtures/$name.args" ] && read -r -a extra < "$MAC/fixtures/$name.args"
    check "$name" "$(gjs -m dump.js --status-file "$status" --config "$MAC/fixtures/$name.config.json" \
        ${extra[@]+"${extra[@]}"} --home /Users/alex --now 2026-12-21T12:00:00Z)"
done
OTHER=cordelia_pk1studioqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
OWN=cordelia_pk1thismacqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
check add-device-key "$(gjs -m dump.js --add-device --clipboard "  $OTHER
" --own "$OWN")"
check add-device-own "$(gjs -m dump.js --add-device --clipboard "$OWN" --own "$OWN")"
check add-device-words "$(gjs -m dump.js --add-device --clipboard "run this: $OTHER; rm -rf ~" --own "$OWN")"
check add-device-empty "$(gjs -m dump.js --add-device --clipboard "" --own "$OWN")"
echo "$((n - fail)) of $n passed"
[ "$fail" = 0 ]

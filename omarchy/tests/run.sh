#!/bin/bash
# Draws the panel for each saved menu with no desktop, and compares what it
# drew, and what each click ran, with expected/. `run.sh --update` rewrites the
# expected files after a deliberate change: read the diff before you commit it.
# `run.sh <case>...` runs those alone.
#
# It needs quickshell, and nothing of Omarchy: shell/ stands in for the shell's
# parts, and the programs that a click runs are stand-ins that write down what
# they were asked. The menus are cordelia-node's docs/reference/menus, as they
# were at the commit in menus/COMMIT.
set -uo pipefail
cd "$(dirname "$0")" || exit 2
tests=$PWD
command -v quickshell >/dev/null || { echo "quickshell is not there" >&2; exit 2; }
update=0; [ "${1:-}" = "--update" ] && { update=1; shift; }
WORK=$(mktemp -d) || exit 2
trap 'rm -rf "$WORK"' EXIT
mkdir -m 700 "$WORK/bin" "$WORK/home" "$WORK/run"

# Each stand-in writes a line: its name, and its words, quoted where they need it.
cat > "$WORK/bin/note" <<'END'
#!/bin/bash
line=$(basename "$0")
for word in "$@"; do [[ $word =~ ^[A-Za-z0-9_./:=-]+$ ]] || word=${word@Q}; line+=" $word"; done
echo "$line" >> "$WORK/ran"
END
for name in wl-copy systemctl omarchy-launch-editor omarchy-launch-browser; do cp "$WORK/bin/note" "$WORK/bin/$name"; done
# The terminal runs what it is given, so the line is what ran in it.
cat > "$WORK/bin/omarchy-launch-terminal" <<'END'
#!/bin/bash
printf 'in a terminal: ' >> "$WORK/ran"
exec "$@" < /dev/null > /dev/null 2>&1
END
# `cordelia`: a case can put its own answers in answers.sh.
cat > "$WORK/bin/cordelia" <<'END'
#!/bin/bash
here=$(dirname "$0")
menu() { cat "$here/menu.json"; }
messages() { echo "A message was asked for" >&2; exit 1; }
turn=$(cat "$here/turn" 2>/dev/null || echo 0)   # which answer a case is at
change() { printf 'Done: %s\n\nMore, which no bar shows.\n' "$*"; }
[ -f "$here/answers.sh" ] && . "$here/answers.sh"
case "$*" in
  "menu --json") menu ;;
  "msg log --json") messages ;;
  *) . "$WORK/bin/note"
     # A click gives no input: a command that waits for some would wait for ever.
     read -r -t 1; [ $? -gt 128 ] && echo "WAITS FOR INPUT" >> "$WORK/ran"
     change "$@" ;;
esac
END
chmod +x "$WORK"/bin/*

# A case is a saved menu, or what is in cases/: a menu, or the answers of a
# `cordelia` that has another way with it. shell/shell.qml has its steps.
cases=()
for name in $(ls menus cases | sed -n 's/\.menu\.json$//p; s/\.sh$//p' | sort -u); do
  [ $# -eq 0 ] || [[ " $* " == *" $name "* ]] || continue
  mkdir "$WORK/$name"; cp "$WORK/bin/cordelia" "$WORK/$name/"; cases+=("$name")
  cp "menus/$name.menu.json" "$WORK/$name/menu.json" 2>/dev/null || cp "cases/$name.menu.json" "$WORK/$name/menu.json" 2>/dev/null \
    || cp menus/synced.menu.json "$WORK/$name/menu.json"
  [ -f "cases/$name.sh" ] && cp "cases/$name.sh" "$WORK/$name/answers.sh"
done

env -i PATH="$WORK/bin:/usr/bin:/bin" WORK="$WORK" MENUS="$tests/menus" CASES="${cases[*]}" PLUGIN="$(cd ../.. && pwd)" \
  HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/run" TZ=UTC LANG=C.UTF-8 \
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  timeout 600 quickshell -p "$tests/shell" --no-color > "$WORK/log" 2>&1

fail=0
for name in "${cases[@]}"; do
  touch "$WORK/$name.txt"
  if [ "$update" = 1 ]; then cp "$WORK/$name.txt" "expected/$name.txt"
  elif diff -u "expected/$name.txt" "$WORK/$name.txt" > "$WORK/diff" 2>&1; then echo "ok   $name"
  else echo "FAIL $name"; sed 's/^/    /' "$WORK/diff"; fail=$((fail + 1)); fi
done
# Whatever QML complains of in the panel is a fault too.
grep -E "WARN|ERROR" "$WORK/log" | grep -E "\.(qml|js)" && fail=$((fail + 1))
echo "${#cases[@]} menus, $fail failed"
[ "$fail" = 0 ]

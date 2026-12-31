menu() { cat "$MENUS/display-on.menu.json"; }
messages() {
  case $turn in
    0) echo '{"schema":2,"own":{"threads":[{"messages":[{"from":"notes","body":"Of another form","mark":"00000000000000000000000000000000"}]}]}}' ;;
    1) echo 'junk' ;;
    2) echo '{"schema":1,"own":{"threads":[]},"shared":{"channels":[]}}' ;;
    3) printf '{"schema":1,"own":{"threads":[{"messages":['
       for i in $(seq 120); do printf '%s{"from":"notes","to":"work","body":"Message %s","mark":null}' "$([ "$i" = 1 ] || echo ,)" "$i"; done
       echo ']}]}}' ;;
  esac
}

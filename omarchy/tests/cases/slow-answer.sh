# The first and the last answer come at once, and the two between them never.
menu() {
  case $turn in 0 | 3) cat "$here/menu.json" ;; *) exec sleep 60 ;; esac
}

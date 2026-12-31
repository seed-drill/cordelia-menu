menu() {
  case $turn in
    0) ;;
    1) echo 'hello' ;;
    2) echo '[]' ;;
    3) echo '{"schema":"1","icon":"synced","tip":"","rows":[]}' ;;
    4) echo '{"schema":1,"icon":"synced","tip":"No rows"}' ;;
    5) echo '{"schema":1,"icon":"synced","tip":"Cut off","rows":[{"title":' ;;
    6) echo '{"schema":1,"icon":["red"],"tip":7,"rows":[null,"a",[],{},{"title":9},{"title":"The one row","detail":{},"level":"blue","icon":4,"checked":"yes","rows":"many"}]}' ;;
  esac
}

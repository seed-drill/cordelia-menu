# After the click one folder more syncs: the titles of the lists have other counts.
change() {
  sed -i -e 's/for 1 folder"/for 2 folders"/' -e 's/"5 other folders/"4 other folders/' "$here/menu.json"
  echo "Synced."
}

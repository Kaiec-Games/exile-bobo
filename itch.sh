#!/bin/sh
# Uploads the current version for all systems to itch.io, page kaiec/exile-dodo.
# ./itch.sh builds and uploads, ./itch.sh copy uploads the last build, ./itch.sh web only the browser version of it, ./itch.sh dry only checks it, ./itch.sh status shows what is online.
# Needs butler, logged in once with "butler login".
set -e
cd "$(dirname "$0")"
page=kaiec/exile-dodo
case "$1" in ""|copy|web|dry) ;; status) exec butler status "$page";; *) echo "Usage: ./itch.sh [copy|web|dry|status]"; exit 2;; esac
command -v butler >/dev/null || { echo "butler is missing: https://itch.io/docs/butler/"; exit 1; }
if [ "$1" != dry ] && ! git diff --quiet HEAD; then echo "There are uncommitted changes, commit them first"; exit 1; fi
[ -n "$1" ] || ./build.sh
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
name="dist/Exile-Dodo-$version"
# the browser version goes up as a folder, so that index.html is at the top
set -- "$1" "$name-Web:html5" "$name-Windows.zip:windows" "$name-Linux.zip:linux" "$name-macOS.zip:mac" "$name-Android.apk:android"
mode=$1; shift
[ "$mode" != web ] || set -- "$1"
for f in "$@"; do [ -s "${f%:*}" ] || { echo "${f%:*} is missing, run ./build.sh"; exit 1; }; done
[ -s "$name-Web/index.html" ] || { echo "$name-Web/index.html is missing"; exit 1; }
for f in "$@"; do
  echo "${f%:*} -> ${f##*:}"
  if [ "$mode" = dry ]; then butler push --dry-run "${f%:*}" "$page:${f##*:}"
  else butler push --userversion "$version" "${f%:*}" "$page:${f##*:}"; fi
done
[ "$mode" = dry ] || { sleep 8; butler status "$page"; }

#!/bin/sh
# Builds for Windows, Linux and macOS into dist/. One platform only: ./build.sh Windows
set -e
cd "$(dirname "$0")"
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
mkdir -p dist; touch dist/.gdignore
one() { # preset, file inside the folder
  dir="dist/Tidewright-$version-$1"; rm -rf "$dir" "$dir.zip"; mkdir -p "$dir"
  godot --headless --path . --export-release "$1" "$dir/$2" >"$dir.log" 2>&1 || { tail -20 "$dir.log"; exit 1; }
  if [ "$1" = macOS ]; then mv "$dir/$2" "$dir.zip"; rm -rf "$dir"
  else cp LICENSE "$dir/"; (cd dist && zip -qr "$(basename "$dir").zip" "$(basename "$dir")"); rm -rf "$dir"; fi
  test -s "$dir.zip"; rm -f "$dir.log"; echo "$dir.zip"
}
[ -n "$1" ] && [ "$1" != Windows ] || one Windows Tidewright.exe
[ -n "$1" ] && [ "$1" != Linux ] || one Linux Tidewright.x86_64
[ -n "$1" ] && [ "$1" != macOS ] || one macOS Tidewright.zip

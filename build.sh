#!/bin/sh
# Builds for Windows, Linux, macOS, Android and the browser into dist/. One only: ./build.sh Web
# Android is signed with the key named by TIDEWRIGHT_UPLOAD_* in ~/.gradle/gradle.properties.
set -e
cd "$(dirname "$0")"
./webrtc.sh
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
mkdir -p dist; touch dist/.gdignore
prop() { sed -n "s/^TIDEWRIGHT_UPLOAD_$1=//p" "$HOME/.gradle/gradle.properties"; }
export_to() { # preset, file
  godot --headless --path . --export-release "$1" "$2" >"dist/$1.log" 2>&1 && test -s "$2" || { tail -20 "dist/$1.log"; exit 1; }
  rm -f "dist/$1.log"
}
one() { # preset, file inside the folder
  dir="dist/Exile-Dodo-$version-$1"; rm -rf "$dir" "$dir.zip" "$dir.apk"
  if [ "$1" = Android ]; then
    export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(prop STORE_FILE)" GODOT_ANDROID_KEYSTORE_RELEASE_USER="$(prop KEY_ALIAS)"
    export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(prop STORE_PASSWORD)"
    export_to Android "$dir.apk"; rm -f "$dir.apk.idsig"; echo "$dir.apk"; return
  fi
  mkdir -p "$dir"; export_to "$1" "$dir/$2"; [ "$1" != Linux ] || chmod +x "$dir/$2"
  if [ "$1" = macOS ]; then mv "$dir/$2" "$dir.zip"; rm -rf "$dir"
  else cp LICENSE "$dir/"; (cd dist && zip -qr "$(basename "$dir").zip" "$(basename "$dir")"); [ "$1" = Web ] || rm -rf "$dir"; fi
  test -s "$dir.zip"; echo "$dir.zip"
}
for p in Windows:Exile-Dodo.exe Linux:Exile-Dodo.x86_64 macOS:Exile-Dodo.zip Android: Web:index.html; do
  [ -n "$1" ] && [ "$1" != "${p%%:*}" ] || one "${p%%:*}" "${p#*:}"
done

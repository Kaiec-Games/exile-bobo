#!/bin/sh
# Builds the signed APK into dist/. Key and passwords come from ~/.gradle/gradle.properties.
set -e
cd "$(dirname "$0")"
prop() { sed -n "s/^TIDEWRIGHT_UPLOAD_$1=//p" "$HOME/.gradle/gradle.properties"; }
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(prop STORE_FILE)"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$(prop KEY_ALIAS)"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(prop STORE_PASSWORD)"
version=$(sed -n 's/^version\/name="\(.*\)"/\1/p' export_presets.cfg)
mkdir -p dist
touch dist/.gdignore
out="dist/Tidewright-$version.apk"
rm -f "$out"
godot --headless --path . --export-release Android "$out"
test -f "$out"
echo "$out"

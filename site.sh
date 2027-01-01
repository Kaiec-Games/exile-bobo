#!/bin/sh
# Puts the last build of the current version on GitHub and on the website kaiec-games.github.io.
# ./site.sh         makes the release with the files for all systems, and copies the browser version into ../kaiec-games.github.io
# AT=<commit> ./site.sh   the same, if the build was made from an older commit
# The website is only changed in its folder: look at it, commit it there and push; pushing publishes it.
set -e
cd "$(dirname "$0")"
site=../kaiec-games.github.io/exile-dodo; repo=Kaiec-Games/exile-bobo
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot); name="dist/Exile-Dodo-$version"
git diff --quiet HEAD || { echo "There are uncommitted changes, commit them first"; exit 1; }
[ -d "$site" ] || { echo "$site is missing"; exit 1; }
for f in "$name-Web/index.html" "$name-Windows.zip" "$name-Linux.zip" "$name-macOS.zip" "$name-Android.apk"; do
  [ -s "$f" ] || { echo "$f is missing, run ./build.sh"; exit 1; }
done
# names without the version, so that the links on the website always lead to the latest one
t=$(mktemp -d)
for f in Windows.zip Linux.zip macOS.zip Android.apk; do cp "$name-$f" "$t/Exile-Dodo-$f"; done
gh release create "v$version" "$t"/* -R "$repo" --target "$(git rev-parse "${AT:-HEAD}")" --title "Exile Dodo $version" \
  --notes "Play in the browser or read more: https://kaiec-games.github.io/exile-dodo/"
rm -rf "$t"
rsync -a --delete "$name-Web/" "$site/play/"
sed -i '' "s/<!--version-->.*<!--\/version-->/<!--version-->$version<!--\/version-->/" "$site/index.html"
git -C "$site" status --short

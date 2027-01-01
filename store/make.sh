#!/bin/sh
# Pictures for Google Play: icon, feature graphic and screenshots in both languages. Takes about a minute.
set -e
cd "$(dirname "$0")/.."
cp art/icon.png store/icon-512.png
t=$(mktemp -d); cp -R store/steam "$t/"
TW_HOME="$t/a" tests/run.sh -s tools/make_steam.gd >"$t/feature.log"
cp "$t/steam/"* store/steam/ # only the feature graphic is wanted here
for l in en de; do
  mkdir -p store/screens/$l
  TW_HOME="$t/$l" OUT="$PWD/store/screens/$l" LANG2=$l LIMIT=110 tests/run.sh --resolution 1920x1080 -s tools/make_store.gd -- --touch --level=high --seed=7 >"$t/$l.log" &
done
wait
grep -h "SCRIPT ERROR\|no place\|^size" "$t"/*.log && exit 1
for f in store/icon-512.png store/feature-1024x500.png; do magick "$f" -alpha off "$f"; done
python3 store/check.py

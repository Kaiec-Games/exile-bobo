#!/bin/sh
# Two real browser pages open and join a game, play and start again. Builds a copy of the project with driver.gd in it.
#   tests/online/run.sh [public]      "public": through the real meeting point and STUN instead of one on this computer
# The installed Chrome is used (empty profile): the firewall of macOS keeps other copies from reaching each other.
#   CLOSE=1: the host closes the page in the end, CODE=…: guest enters that one
#   AGAIN=1: last build; SHOTS=/abs: pictures; BROWSER=…/browser.mjs: runs a script in a page (default: the skill of that name)
set -e
cd "$(dirname "$0")/../.."
T="${TW_HOME:-${TMPDIR:-/tmp}/exile-online}"
B="${BROWSER:-$HOME/.claude/skills/browser-automation/browser.mjs}"
C="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -z "$CODEGPT_BROWSER_PATH" ] && [ -x "$C" ] && export CODEGPT_BROWSER_PATH="$C"
if [ -z "$AGAIN" ]; then
  rm -rf "$T/game" "$T/web"; mkdir -p "$T/game" "$T/web"
  rsync -a --exclude .git --exclude dist --exclude android --exclude store ./ "$T/game/"
  cp tests/online/driver.gd "$T/game/src/driver.gd"
  printf '\n[autoload]\nDriver="*res://src/driver.gd"\n' >> "$T/game/project.godot"
  (cd "$T/game" && godot --headless --path . --export-release Web "$T/web/index.html" 2>&1 | grep -i "error" || true)
  cp "$T/web/index.html" "$T/web/plain.html"
fi
ARGS='"--","--meet=ws://127.0.0.1:8494","--stun="'
[ "$1" = public ] && ARGS=''
sed "s|\"args\":\[\]|\"args\":[$ARGS]|" "$T/web/plain.html" \
  | sed 's#<head>#<head><script>window.LOG=[];for(const k of ["log","error"]){const o=console[k];console[k]=(...a)=>{const s=a.join(" ");if(/ONLINE|error/i.test(s))LOG.push(s);o(...a)}}</script>#' > "$T/web/index.html"
godot --headless --path . -s tests/broker.gd -- 8494 > "$T/broker.txt" 2>&1 & P1=$!
python3 -m http.server 8495 --bind 127.0.0.1 --directory "$T/web" > /dev/null 2>&1 & P2=$!
trap 'kill $P1 $P2 2>/dev/null' EXIT
sleep 2
: > "$T/log.txt"
LOG="$T/log.txt" node "$B" http://127.0.0.1:8495/index.html --script "$PWD/tests/online/pages.mjs" --timeout 60000 > "$T/out.txt" 2>&1 || true
cat "$T/log.txt"
grep -q '"ok": true' "$T/out.txt"

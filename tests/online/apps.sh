#!/bin/sh
# Builds installed versions with driver.gd in them, next to the page of run.sh: tests/online/apps.sh [macOS] [Linux] [Windows] [Android]
#   Arguments of a build, after "--": --who=host or --who=guest=CODE, [--meet=… --stun=]
#   Android always hosts and has an ID of its own, so the real game on the device stays as it is: adb logcat -s godot shows the code.
set -e
cd "$(dirname "$0")/../.."
T="${TW_HOME:-${TMPDIR:-/tmp}/exile-online}"
rm -rf "$T/apps" "$T/appgame"; mkdir -p "$T/apps" "$T/appgame"
rsync -a --exclude .git --exclude dist --exclude android --exclude store ./ "$T/appgame/"
cp tests/online/driver.gd "$T/appgame/src/driver.gd"
printf '\n[autoload]\nDriver="*res://src/driver.gd"\n' >> "$T/appgame/project.godot"
sed -i.bak 's/^\[application\]/[application]\
run\/flush_stdout_on_print=true/' "$T/appgame/project.godot"
cd "$T/appgame"
sed -i.bak -e 's/^package\/unique_name=.*/package\/unique_name="com.kaiec.islandshooter.test"\
command_line\/extra_args="-- --who=host"/' -e 's/^package\/name=.*/package\/name="Dodo Test"/' export_presets.cfg
godot --headless --path . --import > /dev/null 2>&1
for p in "$@"; do
  case $p in macOS) f=a.zip;; Linux) f=dodo-test.x86_64;; Windows) f=dodo-test.exe;; Android) f=test.apk;; esac
  how=--export-release; [ $p != Android ] || how=--export-debug
  mkdir -p "$T/apps/$p"; godot --headless --path . $how $p "$T/apps/$p/$f" > "$T/apps/$p.log" 2>&1 || true
  grep -i "error" "$T/apps/$p.log" || true
  [ $p != macOS ] || (cd "$T/apps/macOS" && unzip -q a.zip && rm a.zip)
  ls -la "$T/apps/$p"
done

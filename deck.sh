#!/bin/sh
# Builds the Linux version and copies it to a Steam Deck over SSH, into ~/Games/Exile-Dodo.
# ./deck.sh builds and copies, ./deck.sh copy sends the last build again. DECK=name for another SSH host than "deck".
set -e
cd "$(dirname "$0")"
host=${DECK:-deck}
case "$1" in ""|copy) ;; *) echo "Usage: ./deck.sh [copy]"; exit 2;; esac
ssh -o ConnectTimeout=8 "$host" 'mkdir -p ~/Games/Exile-Dodo' || { echo "No connection to $host. Is the Deck awake and in the same network?"; exit 1; }
[ "$1" = copy ] || ./build.sh Linux
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
name="Exile-Dodo-$version-Linux"
[ -s "dist/$name.zip" ] || { echo "dist/$name.zip is missing, run ./deck.sh without copy"; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
unzip -q "dist/$name.zip" -d "$tmp"
# rsync swaps the finished file in at the end: a broken connection or a running game does no harm
rsync -rtpz "$tmp/$name/" "$host:Games/Exile-Dodo/"
ssh "$host" 'test -x ~/Games/Exile-Dodo/Exile-Dodo.x86_64'
echo "$version is on the Deck: ~/Games/Exile-Dodo/Exile-Dodo.x86_64"

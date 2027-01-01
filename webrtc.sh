#!/bin/sh
# Fetches the official WebRTC extension of the Godot project into addons/webrtc_native. Installed versions need it to play
# with a code; browsers bring their own. Without it the game still runs, only with the local network.
# 1.2.2 keeps Godot from closing on macOS after a connection (issue 206 there), so look before raising the version.
set -e
cd "$(dirname "$0")"
version=1.2.1
sum=f37d03da03da3ff0d092542a04586644f889135cb7a1c3566ad57513203a553b
to=addons/webrtc_native
[ "$(cat "$to/VERSION" 2>/dev/null)" = "$version" ] && exit 0
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/a.zip" "https://github.com/godotengine/webrtc-native/releases/download/$version-stable/godot-extension-webrtc_native.zip"
[ "$(shasum -a 256 "$tmp/a.zip" | cut -d' ' -f1)" = "$sum" ] || { echo "The WebRTC extension is not the expected file"; exit 1; }
unzip -q "$tmp/a.zip" -d "$tmp"
mkdir -p addons; rm -rf "$to"; mv "$tmp/addons/webrtc_native" "$to"
# only the systems we build for
find "$to/lib" \( -name '*.ios.*' -o -name '*32.*' -o -name '*linux*arm64*' -o -name '*windows*arm64*' -o -name '*android*x86_64*' \) -delete
sed -i.bak -E '/^(ios\.|[a-z]+\.[a-z]+\.(x86_32|arm32)|linux\..*arm64|windows\..*arm64|android\..*x86_64)/d' "$to/webrtc_native.gdextension"; rm "$to"/*.bak
echo "$version" > "$to/VERSION"
godot --headless --path . --import > /dev/null 2>&1
echo "WebRTC extension $version is in $to"

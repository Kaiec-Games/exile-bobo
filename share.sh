#!/bin/sh
# Shows a download page for the Android version in the local network, with a QR code. Ctrl+C ends it.
# ./share.sh [port]   Uses the APKs of the current version in dist/. The Mac stays awake meanwhile.
cd "$(dirname "$0")"
# the system's own Python: the macOS firewall lets it through without asking
exec caffeinate -i /usr/bin/python3 tools/share.py "$@"

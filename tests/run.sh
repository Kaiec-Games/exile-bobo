#!/bin/sh
# Runs godot with the given arguments, stops at the first script error or after LIMIT seconds (default 60).
cd "$(dirname "$0")/.."
# parallel runs need separate TW_HOME folders, or they corrupt the shader cache and show nothing
[ -n "$TW_HOME" ] && mkdir -p "$TW_HOME" && export HOME="$TW_HOME"
exec perl -e '
my $pid = open(my $o, "-|") // die; if (!$pid) { open(STDERR, ">&STDOUT"); exec "godot", "--path", ".", @ARGV; }
my $bad = 0; $SIG{ALRM} = sub { print "TIMEOUT\n"; kill 9, $pid; exit 2 }; alarm($ENV{LIMIT} || 60);
while (<$o>) { next if /^\s*$|^Godot Engine|^OpenGL/; print; if (/SCRIPT ERROR/) { $bad = 1; print scalar(<$o>) for 1..4; kill 9, $pid; last } }
waitpid($pid, 0); exit($bad || ($? >> 8));' -- "$@"

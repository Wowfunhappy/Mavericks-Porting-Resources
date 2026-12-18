#!/bin/bash
# On Mavericks, pass the wrapper path. Omit it to compare a native SDK and runtime.
# Intel 15.8.3 reference runs in Mavergreen/recaulk: 50277723129 (edge),
# 50278051309 (move), 50278355580 (manual). Each ran xcrun clang -fobjc-arc
# on the corresponding probe with -framework Cocoa, then ran the executable.
# Runs 50278743190 and 50278869410 cover registration and direct ownership.
set -eu
tests=$(dirname "$0")
tmp=$(mktemp -d -t layout)
trap 'rm -rf "$tmp"' EXIT
clang -fobjc-arc "$tests/layout.m" -framework Cocoa -o "$tmp/layout"
"$tmp/layout" "$@" >"$tmp/observed"
diff -u "$tests/layout.expected" "$tmp/observed"

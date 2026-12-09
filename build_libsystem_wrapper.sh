#!/bin/sh
# Package the shared Recaulk implementation for binaries patched to load the
# historical libSystemWrapper name. Source stays in the recaulk submodule.
# Usage: sh build_libsystem_wrapper.sh [output.dylib]
set -eu
ROOT="$(cd "$(dirname "$0")" && pwd)"
sh "$ROOT/build_recaulk.sh" build
BUILT="$ROOT/.mavergreen-work/build/recaulk/stage/usr/local/mavergreen/recaulk/lib/libRecaulkSystem.dylib"
OUT="${1:-$ROOT/.mavergreen-work/libSystemWrapper.dylib}"
# Copy and rename so a running consumer keeps its existing mapped inode.
TMP="$OUT.tmp.$$"
trap 'rm -f "$TMP"' EXIT HUP INT TERM
cp "$BUILT" "$TMP"
install_name_tool -id '@loader_path/libSystemWrapper.dylib' "$TMP"
chmod 755 "$TMP"
mv -f "$TMP" "$OUT"
printf 'Built %s\n' "$OUT"

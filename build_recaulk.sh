#!/bin/sh
# Build the submodule with the Apple command-line tools.
# Usage: sh build_recaulk.sh [build|test]
set -eu
ROOT="$(cd "$(dirname "$0")" && pwd)"
case "${1:-build}" in
  build) target=all ;;
  test) target=test ;;
  *) echo "usage: sh build_recaulk.sh [build|test]" >&2; exit 2 ;;
esac

[ -f "$ROOT/recaulk/Makefile" ] || (cd "$ROOT" && git submodule update --init recaulk)
# Keep make's marked directories separate from older release builds.
build="$ROOT/.mavergreen-work/build/recaulk"
PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH
export PATH
exec /usr/bin/make -C "$ROOT/recaulk" OUT="$build/out" WORK="$build/obj" "$target"

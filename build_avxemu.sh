#!/bin/sh
# Build the avxemu submodule with the Apple tools and CMake 3.25+.
# Usage: sh build_avxemu.sh [build|test|install] [public-directory]
# Set CLAUDE_BIN to include upstream's tests against a patched Claude binary.
# AVXEMU_RECAULK_PREFIX can reuse an already-built Recaulk installation.
set -eu
ROOT="$(cd "$(dirname "$0")" && pwd)"
ACTION="${1:-test}"
case "$ACTION" in build|test|install) ;; *) echo "usage: $0 [build|test|install] [public-directory]" >&2; exit 2 ;; esac
WORK="$ROOT/.mavergreen-work"
OUT="$WORK/build/avxemu"
PUBLIC="${2:-${PUBLIC:-$ROOT/../Mavericks Forever/public/claude}}"
target=test
[ "$ACTION" != build ] || target=all

# Check before building Recaulk or fetching any missing submodules.
for tool in cmake ctest; do
    if ! "$tool" --version 2>/dev/null | awk -F '[ .]' 'NR == 1 { exit !($3 > 3 || ($3 == 3 && $4 >= 25)) } END { if (!NR) exit 1 }'; then
        echo "build_avxemu: need CMake 3.25 or newer (cmake and ctest on PATH)" >&2
        exit 1
    fi
done
[ -f "$ROOT/avxemu/README.md" ] || (cd "$ROOT" && git submodule update --init avxemu)
if [ ! -f "$ROOT/avxemu/Makefile" ]; then
    echo "build_avxemu: run git submodule update --init avxemu to get its standalone Makefile" >&2
    exit 1
fi

mkdir -p "$OUT"
if [ -z "${AVXEMU_RECAULK_PREFIX:-}" ]; then
    if ! sh "$ROOT/build_recaulk.sh" build > "$WORK/avxemu-recaulk.log" 2>&1; then
        tail -40 "$WORK/avxemu-recaulk.log" >&2
        exit 1
    fi
    AVXEMU_RECAULK_PREFIX="$WORK/build/recaulk/out"
fi
export AVXEMU_RECAULK_PREFIX
export CMAKE_BUILD_PARALLEL_LEVEL="${JOBS:-2}"
/usr/bin/make -C "$ROOT/avxemu" "$target"

# Preserve the helper's output path and replace mapped libraries by rename.
publish() {
    if [ -d "$1/libavxemu.dylib" ]; then
        echo "build_avxemu: $1/libavxemu.dylib is a directory" >&2
        exit 1
    fi
    TEMP=$(mktemp "$1/.libavxemu.XXXXXX")
    trap 'rm -f "$TEMP"' EXIT HUP INT TERM
    cp "$ROOT/avxemu/out/lib/libavxemu.dylib" "$TEMP"
    chmod 755 "$TEMP"
    mv -f "$TEMP" "$1/libavxemu.dylib"
    trap - EXIT HUP INT TERM
}
publish "$OUT"
if [ "$ACTION" = install ]; then
    publish "$PUBLIC"
    printf 'Installed %s/libavxemu.dylib\n' "$PUBLIC"
fi
printf 'Built %s/libavxemu.dylib\n' "$OUT"

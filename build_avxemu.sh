#!/bin/sh
# Build the avxemu submodule without installing toolchains system-wide.
# Usage: sh build_avxemu.sh [build|test|install] [public-directory]
# Set CLAUDE_BIN to include upstream's tests against a patched Claude binary.
# AVXEMU_RECAULK_PREFIX can reuse an already-built Recaulk installation.
set -eu
ROOT="$(cd "$(dirname "$0")" && pwd)"
ACTION="${1:-test}"
case "$ACTION" in build|test|install) ;; *) echo "usage: $0 [build|test|install] [public-directory]" >&2; exit 2 ;; esac
WORK="$ROOT/.mavergreen-work"
CACHE="$WORK/cache"
OUT="$WORK/build/avxemu"
PUBLIC="${2:-${PUBLIC:-$ROOT/../Mavericks Forever/public/claude}}"
for sub in avxemu recaulk shipyard; do
    [ -f "$ROOT/$sub/README.md" ] || git -C "$ROOT" submodule update --init "$sub"
done
mkdir -p "$WORK/tmp" "$WORK/build" "$CACHE"
export TMPDIR="$WORK/tmp/"
export SHIPYARD_SCRIPTS="$ROOT/shipyard/scripts"
export MAVERICKS_SDK_CACHE="$CACHE/sdk"
export MAVERGREEN_PKG_CACHE="$CACHE/pkgs"
export MAVERGREEN_CLANG22_CACHE="$CACHE/clang22"
export CLANG22_INSTALLED="$WORK/no-installed-clang22"
export STEVEDORE_CACHE="$CACHE/stevedore"
export MAVERGREEN_DRYDOCK_CACHE="$CACHE/drydock"
export MAVERGREEN_DRYDOCK_INSTALLED="$WORK/no-installed-drydock"

# 10.9's fma has incorrect cancellation results. Recaulk supplies its exact
# software implementation; CPU dispatch must stay out of the emulator itself.
RECAULK="${AVXEMU_RECAULK_PREFIX:-$WORK/build/recaulk/out}"
if [ -z "${AVXEMU_RECAULK_PREFIX:-}" ]; then
    if ! sh "$ROOT/build_recaulk.sh" build > "$WORK/avxemu-recaulk.log" 2>&1; then
        tail -40 "$WORK/avxemu-recaulk.log" >&2; exit 1
    fi
fi
[ -f "$RECAULK/lib/librecaulk.a" ] && [ -f "$RECAULK/include/recaulk/recaulk/_names_math.h" ] \
    || { echo "build_avxemu: incomplete Recaulk prefix: $RECAULK" >&2; exit 1; }
CLANG22="$(sh "$ROOT/recaulk/build/fetch-clang22.sh")"
# AVXEmu needs CMake even when the caller supplies a Recaulk prefix.
CMAKE_DIR="$(sh "$SHIPYARD_SCRIPTS/fetch_product_pkg.sh" cmake \
    "$(tr -d ' \t\n' < "$ROOT/shipyard/components/cmake/version")" "$CACHE/cmake")"
CMAKE="$CMAKE_DIR/bin/cmake"
SHIPYARD="$CACHE/shipyard"
# Install the pinned Shipyard modules beside the cached CMake product, as its
# launcher requires. This is a workspace-local install, with no updater.
"$CMAKE" -S "$ROOT/shipyard" -B "$WORK/build/shipyard" \
    -DCMAKE_INSTALL_PREFIX="$SHIPYARD" -DSHIPYARD_BUILD_UPDATER=OFF
"$CMAKE" --install "$WORK/build/shipyard"
MODULES="$SHIPYARD/share/cmake/MavericksShipyard"
# Match upstream's Clang 22 release build. Apple clang 6 ignores the FMA
# assembly-name redirect and would pull Recaulk's hardware dispatch back in.
"$SHIPYARD/bin/shipyard-cmake" -S "$ROOT/avxemu" -B "$OUT" \
    -DMavericksShipyard_DIR="$MODULES" \
    -DCMAKE_TOOLCHAIN_FILE="$MODULES/MavericksToolchain.cmake" \
    -DCMAKE_C_COMPILER="$CLANG22/bin/clang" -DCMAKE_ASM_COMPILER="$CLANG22/bin/clang" \
    -DMAVERICKS_REQUIRE_APPLECLANG=OFF \
    -DCMAKE_C_FLAGS="--no-default-config --target=x86_64-apple-macos10.9 -isystem \"$RECAULK/include/recaulk\" -DRECAULK_NO_CPU_DISPATCH" \
    -DCMAKE_ASM_FLAGS="--no-default-config --target=x86_64-apple-macos10.9" \
    -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld --ld-path=\"$CLANG22/bin/ld64.lld\"" \
    -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=lld --ld-path=\"$CLANG22/bin/ld64.lld\"" \
    -DCMAKE_C_STANDARD_LIBRARIES="\"$RECAULK/lib/librecaulk.a\"" \
    -DAVXEMU_BUILD_UPDATER=OFF -DMAVERICKS_NO_RENOVATE_SCAFFOLD=ON
"$CMAKE" --build "$OUT" --parallel "${JOBS:-2}"
if [ "$ACTION" != build ]; then
    "$CACHE/cmake/bin/ctest" --test-dir "$OUT" --output-on-failure
fi
if [ "$ACTION" = install ]; then
    # Rename over the destination so existing consumers keep their mapped inode.
    TEMP="$PUBLIC/libavxemu.dylib.tmp.$$"
    trap 'rm -f "$TEMP"' EXIT HUP INT TERM
    cp "$OUT/libavxemu.dylib" "$TEMP"
    chmod 755 "$TEMP"
    mv -f "$TEMP" "$PUBLIC/libavxemu.dylib"
    printf 'Installed %s/libavxemu.dylib\n' "$PUBLIC"
fi
printf 'Built %s/libavxemu.dylib\n' "$OUT"

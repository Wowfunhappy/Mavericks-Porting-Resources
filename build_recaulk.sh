#!/bin/sh
# Builds the recaulk submodule with the shipyard submodule's scripts, keeping every download, cache, build
# tree and temporary file inside .mavergreen-work/ beside this script. Nothing is installed system-wide or
# written outside this directory, apart from the transient symlink described below.
#
#   usage: sh build_recaulk.sh [build|test]
#     build (default)  builds recaulk into .mavergreen-work/build/recaulk; the staged install tree is its
#                      stage/usr/local/mavergreen/recaulk
#     test             builds, then runs recaulk's test suite through shipyard's run-repo-tests.sh
#
# MacPorts' Makefile, which recaulk's build runs, splits its compiler and flags on spaces. When this
# script's directory path contains a space, the script runs itself through a symlink to that directory
# from a fresh space-free temporary directory, and removes the symlink when it exits.
#
# Pinned inputs: the submodule commits of recaulk/ and shipyard/; the MacOSX10.9 SDK (shipyard's
# sdk-pins.sh); clang22, drydock and MacPorts legacy-support (recaulk/components/); CMake
# (shipyard/components/cmake/version), used only in script mode to validate recaulk's SDK metadata recipes.
# Each download is checksum-verified by shipyard's fetch scripts and cached under .mavergreen-work/cache/.
set -eu
ROOT="$(cd "$(dirname "$0")" && pwd)"
case "$ROOT" in
  *' '*)
    link_dir="$(mktemp -d /tmp/mavergreen-root.XXXXXX)"
    trap 'rm -rf "$link_dir"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    ln -s "$ROOT" "$link_dir/root"
    rc=0
    sh "$link_dir/root/$(basename "$0")" "$@" || rc=$?
    [ "$rc" -ne 0 ] || echo "build_recaulk: build tree is $ROOT/.mavergreen-work/build/recaulk" >&2
    exit "$rc" ;;
esac
WORK="$ROOT/.mavergreen-work"
CACHE="$WORK/cache"

for sub in recaulk shipyard; do
  [ -f "$ROOT/$sub/README.md" ] || git -C "$ROOT" submodule update --init "$sub"
done

mkdir -p "$CACHE" "$WORK/tmp" "$WORK/build"

export SHIPYARD_SCRIPTS="$ROOT/shipyard/scripts"
export MAVERICKS_SDK_CACHE="$CACHE/sdk"
export MAVERGREEN_CLANG22_CACHE="$CACHE/clang22"
export MAVERGREEN_PKG_CACHE="$CACHE/pkgs"
export STEVEDORE_CACHE="$CACHE/stevedore"
export MAVERICKS_SOURCE_CACHE="$CACHE/sources"
export MAVERGREEN_DRYDOCK_CACHE="$CACHE/drydock"
export MAVERGREEN_TAR_CACHE="$CACHE/tars"
export MAVERGREEN_HOST_LIBCXX_CACHE="$CACHE/host-libcxx"
export XDG_CACHE_HOME="$CACHE/xdg"
# Paths that never exist, so shipyard ignores any Mavergreen tools installed under /usr/local/mavergreen
# and uses only the copies fetched into the cache.
export CLANG22_INSTALLED="$WORK/no-installed-clang22"
export MAVERGREEN_DRYDOCK_INSTALLED="$WORK/no-installed-drydock"
export SHIPYARD_MG_PREFIX="$WORK/no-installed-mavergreen"
export RECAULK_BUILD="$WORK/build/recaulk"
export TMPDIR="$WORK/tmp/"

CMAKE_DIR="$(sh "$SHIPYARD_SCRIPTS/fetch_product_pkg.sh" cmake \
  "$(tr -d ' \t\n' < "$ROOT/shipyard/components/cmake/version")" "$CACHE/cmake")"
[ -x "$CMAKE_DIR/bin/cmake" ] || { echo "build_recaulk: $CMAKE_DIR has no bin/cmake" >&2; exit 1; }
export PATH="$CMAKE_DIR/bin:$PATH"

# clang resolves its own executable's real path to find its built-in and libc++ headers, which would bring
# a space back into the paths MacPorts' Makefile and recaulk's dependency scans split on. recaulk's build
# takes its clang22 prefix from CL, so CL names a shim prefix: its clang drivers run clang22 through this
# script's own path with -no-canonical-prefixes, and every other entry links to clang22's.
CLANG22="$(sh "$ROOT/recaulk/build/fetch-clang22.sh")"
export CL="$WORK/clang22-shim"
rm -rf "$CL"
mkdir -p "$CL/bin"
for e in "$CLANG22"/*; do
  [ "$(basename "$e")" = bin ] || ln -s "$e" "$CL/$(basename "$e")"
done
for t in "$CLANG22"/bin/*; do
  name="$(basename "$t")"
  case "$name" in
    clang|clang++|clang-22|clang-cpp)
      printf '#!/bin/sh\nexec "%s" -no-canonical-prefixes "$@"\n' "$t" > "$CL/bin/$name"
      chmod +x "$CL/bin/$name" ;;
    *) ln -s "$t" "$CL/bin/$name" ;;
  esac
done

case "${1:-build}" in
  build)
    sh "$ROOT/recaulk/build/build-lib.sh" ;;
  test)
    sh "$ROOT/recaulk/build/build-lib.sh"
    cd "$ROOT/recaulk"
    sh "$SHIPYARD_SCRIPTS/run-repo-tests.sh" ;;
  *)
    echo "usage: sh build_recaulk.sh [build|test]" >&2; exit 2 ;;
esac

#!/bin/sh
# Build in a scratch bundle. Never run a game or write to a real bundle.
set -eu
cd "$(dirname "$0")/.."
if grep -nE '/Users/|/tmp/[a-z_]+_stubs[.]' build_wrappers.sh; then
    echo "personal or shared path in build_wrappers.sh" >&2
    exit 1
fi
scratch=$(mktemp -d "${TMPDIR:-/tmp}/wrapper inventory.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
app="$scratch/Test Game.app"
dir="$app/Contents/MacOS"
mkdir -p "$dir"
clang tests/ex-zodiac.m -Wl,-headerpad_max_install_names \
    -framework CoreGraphics -framework QuartzCore -framework AppKit \
    -framework CoreVideo -framework CoreFoundation -lc++ -lobjc -o "$dir/Ex-Zodiac"
cp "$dir/Ex-Zodiac" "$scratch/original"
if INSTALL_NAME_TOOL=/usr/bin/false bash build_wrappers.sh "$app" >"$scratch/bad.log" 2>&1; then exit 1; fi
cmp "$dir/Ex-Zodiac" "$scratch/original"
[ "$(ls -A "$dir")" = Ex-Zodiac ]
bash build_wrappers.sh "$app"
otool -L "$dir/Ex-Zodiac" >"$scratch/loads"
for name in CoreGraphics QuartzCore AppKit CoreVideo CoreFoundation System cxx objc; do
    lib="lib${name}Wrapper.dylib"
    grep -Fq "@loader_path/$lib " "$scratch/loads"
    otool -D "$dir/$lib" | grep -Fxq "@loader_path/$lib"
    grep -Fq "$lib" recipes/ex-zodiac.md
    [ "$name" != System ] || continue
    nm -gU "$dir/$lib" | awk 'NF>=3 {print $NF}' | LC_ALL=C sort > "$scratch/$name"
    awk -v n="$name" '$1==n {print $2}' tests/ex-zodiac.exports >"$scratch/expected"
    diff -u "$scratch/expected" "$scratch/$name"
done
awk '/^cat > / {print $3}' build_wrappers.sh >"$scratch/blocks"
while read -r src; do
    filename=$(basename "$src" | tr -d '"')
    grep -Fq "$filename" recipes/ex-zodiac.md
done <"$scratch/blocks"
"$dir/Ex-Zodiac" "$dir/libcxxWrapper.dylib"
echo "all eight wrapper IDs and loads checked"

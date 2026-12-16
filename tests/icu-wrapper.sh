#!/bin/sh
# Use a verified standalone ICU tree and Drydock. Never modify either input.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
prefix=${1:?usage: sh tests/icu-wrapper.sh PREFIX}
lib="$prefix/lib/libicucore.dylib"
[ -f "$lib" ] || { echo "missing $lib" >&2; exit 1; }
tmp=$(mktemp -d "${TMPDIR:-/tmp}/icu test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
nm -gU "$lib" >"$tmp/exports"
for sym in ubrk_clone ulistfmt_openForType unumf_openForSkeletonAndLocale; do
    grep -q " T _$sym\$" "$tmp/exports" || { echo "missing $sym" >&2; exit 1; }
done
otool -L "$lib" | awk 'NR==2 {
    split($4, v, ".")
    if ($1=="@rpath/libicucore.dylib" && (v[1]+0>76 || (v[1]==76 && v[2]+0>=1))) ok=1
} END {exit !ok}' || { echo "expected @rpath/libicucore.dylib with compatibility >= 76.1" >&2; exit 1; }
drydock=${DRYDOCK_PREFIX:+"$DRYDOCK_PREFIX/bin/"}drydock-macho-rewrite
mkdir "$tmp/bundle"
cp "$lib" "$tmp/bundle/libicucoreWrapper.dylib"
clang -std=c11 -mmacosx-version-min=10.9 -I"$prefix/include" "$here/icu-client.c" \
    "$lib" -framework CoreFoundation -Wl,-headerpad_max_install_names -o "$tmp/input"
"$drydock" imports "$tmp/input" >"$tmp/imports"
awk 'NR==FNR { names[$NF]=1; next }
     $4=="@rpath/libicucore.dylib" {
         if (!($5 in names) || $5 ~ /^__Z/) exit 1
         seen[$5]=1
     }
     END { if (!seen["_ubrk_clone"] || !seen["_ulistfmt_openForType"] ||
               !seen["_unumf_openForSkeletonAndLocale"]) exit 1 }' "$tmp/exports" "$tmp/imports"
echo 'dylib replace @rpath/libicucore.dylib @loader_path/libicucoreWrapper.dylib' |
    "$drydock" "$tmp/input" "$tmp/bundle/client"
otool -L "$tmp/bundle/client" | grep -F '@loader_path/libicucoreWrapper.dylib'
mv "$tmp/bundle" "$tmp/moved bundle"
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH DYLD_INSERT_LIBRARIES
DYLD_PRINT_LIBRARIES=1 "$tmp/moved bundle/client" "$tmp/moved bundle/libicucoreWrapper.dylib" 2>"$tmp/images" || { cat "$tmp/images" >&2; exit 1; }
grep -F '/moved bundle/libicucoreWrapper.dylib' "$tmp/images"
if grep -F '/usr/local/mavergreen/' "$tmp/images"; then exit 1; fi
echo "ICU relocation passed"

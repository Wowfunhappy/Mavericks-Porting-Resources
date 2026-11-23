#!/bin/bash
set -eu
SOURCE_DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT_DIR="${1:-$SOURCE_DIR/build}"
mkdir -p "$OUTPUT_DIR"
clang -arch x86_64 -Wall -Wextra -Werror -O2 -mmacosx-version-min=10.9 -dynamiclib \
    "$SOURCE_DIR/vimage_no_avx2.c" \
    -Wl,-install_name,@rpath/libvimage-no-avx2.dylib \
    -o "$OUTPUT_DIR/libvimage-no-avx2.dylib"
printf 'Built %s/libvimage-no-avx2.dylib\n' "$OUTPUT_DIR"

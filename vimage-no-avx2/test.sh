#!/bin/bash
set -eu
SOURCE_DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT_DIR="$SOURCE_DIR/build"
bash "$SOURCE_DIR/build.sh" "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR/results"
for api_path in cgimage direct; do
    for format in rgba bgra; do
        extra_flags=(-DTEST_RGBA_DEST)
        if [ "$format" = bgra ]; then extra_flags=(-DTEST_BGRA_DEST); fi
        source_file="$SOURCE_DIR/tests/test_vimage.c"
        if [ "$api_path" = direct ]; then source_file="$SOURCE_DIR/tests/test_direct_converter.c"; fi
        clang -arch x86_64 -Wall -Wextra -Werror -O2 -mmacosx-version-min=10.9 "${extra_flags[@]}" \
            "$source_file" -framework Accelerate -framework CoreGraphics \
            -framework CoreFoundation -framework ImageIO -o "$OUTPUT_DIR/test-$api_path-$format"
        for mode in baseline no-avx2; do
            result_prefix="$OUTPUT_DIR/results/$api_path-$format-$mode"
            status=0
            env DYLD_INSERT_LIBRARIES="$OUTPUT_DIR/libvimage-no-avx2.dylib" \
                VIMAGE_AVX2_TEST_MODE="$mode" "$OUTPUT_DIR/test-$api_path-$format" \
                "$result_prefix" > "$result_prefix.log" 2>&1 || status=$?
            printf '%s %s %s: exit %s\n' "$api_path" "$format" "$mode" "$status"
            if [ "$mode" = no-avx2 ] && [ "$status" != 0 ]; then exit "$status"; fi
            if [ "$mode" = baseline ] && [ "$status" -gt 1 ]; then exit "$status"; fi
        done
    done
done

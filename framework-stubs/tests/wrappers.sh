#!/bin/bash
# Run on Mavericks after sh build_recaulk.sh build.
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/framework tests.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
build=framework-stubs/build_stubs.sh
tests=framework-stubs/tests
clang "$tests/load.c" -o "$tmp/load"
export PYTHONDONTWRITEBYTECODE=1
PYTHON=
for major in 2 3; do
    py=
    for candidate in "python$major" python2.7 python; do
        if command -v "$candidate" >/dev/null &&
            [ "$("$candidate" -c 'import sys; print(sys.version_info[0])')" = "$major" ]; then
            py=$candidate
            break
        fi
    done
    if [ -z "$py" ]; then
        echo "SKIP Python $major unavailable"
        continue
    fi
    echo "Checking Python $major with $(command -v "$py")"
    export PYTHON="$py"
    bash "$build" "$tmp" Security IOKit libobjc.A.dylib AppKit AVFoundation Foundation CoreVideo CoreServices QuartzCore VideoToolbox AuthenticationServices UserNotifications
    "$py" "$tests/manifest.py" nm
    mkdir -p "$tmp/bad"
    printf '#!/bin/sh\nexit 43\n' >"$tmp/bad/nm"
    chmod +x "$tmp/bad/nm"
    if PATH="$tmp/bad:$PATH" bash "$build" "$tmp" IOKit 2>"$tmp/error"; then exit 1; fi
    grep -q 43 "$tmp/error"
    "$py" "$tests/manifest.py" "$tmp" Security IOKit libobjc.A.dylib AppKit AVFoundation Foundation CoreVideo CoreServices QuartzCore VideoToolbox AuthenticationServices UserNotifications
done
[ -n "$PYTHON" ] || { echo "Python required" >&2; exit 1; }
# A stale archive must fail at link time, even if the file exists.
mkdir -p "$tmp/stale/lib"
echo 'int placeholder;' | clang -x c -c - -o "$tmp/stale/empty.o"
ar rcs "$tmp/stale/lib/librecaulk.a" "$tmp/stale/empty.o"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" CoreVideo 2>"$tmp/error"; then exit 1; fi
grep -q '_CVBufferCopyAttachments' "$tmp/error"

prefix=${RECAULK_PREFIX:-"$PWD/.mavergreen-work/build/recaulk/out"}
cp "$prefix/lib/librecaulk-objc.a" "$tmp/stale/lib/"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" AppKit 2>"$tmp/error"; then exit 1; fi
grep -q '_NSTextListMarkerDisc' "$tmp/error"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" AVFoundation 2>"$tmp/error"; then exit 1; fi
grep -q '_AVVideoCodecTypeHEVC' "$tmp/error"

if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" Foundation 2>"$tmp/error"; then exit 1; fi
grep -q '_NSFileProtectionComplete' "$tmp/error"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" QuartzCore 2>"$tmp/error"; then exit 1; fi
grep -q '_kCACornerCurveCircular' "$tmp/error"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" VideoToolbox 2>"$tmp/error"; then exit 1; fi
grep -q '_kVTCompressionPropertyKey_BaseLayerFrameRateFraction' "$tmp/error"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" AuthenticationServices 2>"$tmp/error"; then exit 1; fi
grep -q '_ASAuthorizationPublicKeyCredentialAttestationKindDirect' "$tmp/error"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" UserNotifications 2>"$tmp/error"; then exit 1; fi
grep -q '_UNNotificationDefaultActionIdentifier' "$tmp/error"

# Simulate a current C archive paired with the previous Objective-C providers.
cp "$prefix/lib/librecaulk.a" "$tmp/stale/lib/"
ar -d "$tmp/stale/lib/librecaulk-objc.a" color-hsb.o
ranlib "$tmp/stale/lib/librecaulk-objc.a"
if RECAULK_PREFIX="$tmp/stale" bash "$build" "$tmp/stale" AppKit 2>"$tmp/error"; then exit 1; fi
grep -q '___recaulk_objc_activate_color_hsb' "$tmp/error"

clang "$tests/strings.c" -framework CoreFoundation -o "$tmp/strings"
"$tmp/strings" "$tmp/libAppKitWrapper.dylib" "$tmp/libAVFoundationWrapper.dylib" \
    "$tmp/libFoundationWrapper.dylib" \
    "$tmp/libQuartzCoreWrapper.dylib" \
    "$tmp/libVideoToolboxWrapper.dylib" \
    "$tmp/libAuthenticationServicesStub.dylib" \
    "$tmp/libUserNotificationsStub.dylib"
clang -fobjc-arc "$tests/appkit.m" -framework AppKit -o "$tmp/appkit"
"$tmp/appkit" "$tmp/libAppKitWrapper.dylib"
"$tmp/appkit" "$tmp/libAppKitWrapper.dylib" existing

clang -fobjc-arc "$tests/foundation.m" -framework Foundation -o "$tmp/foundation"
"$tmp/foundation" "$tmp/libFoundationWrapper.dylib"
"$tmp/foundation" "$tmp/libFoundationWrapper.dylib" existing

clang "$tests/bundle-urls.c" -L"$tmp" -lCoreServicesWrapper -framework CoreFoundation \
    -Wl,-rpath,"$tmp" -o "$tmp/bundle-urls"
"$tmp/bundle-urls"
clang "$tests/color.c" -framework CoreFoundation -L"$tmp" -lCoreVideoWrapper -Wl,-rpath,"$tmp" -o "$tmp/color"
"$tmp/color"
if "$tmp/load" "$tmp/libIOKitWrapper.dylib" _deliberatelyAbsent >"$tmp/missing" 2>/dev/null; then exit 1; fi
grep -qx _deliberatelyAbsent "$tmp/missing"
clang "$tests/behavior.m" -framework Foundation -framework IOKit -o "$tmp/behavior"
"$tmp/behavior" "$tmp/libIOKitWrapper.dylib" "$tmp/libSecurityWrapper.dylib" "$tmp/libobjcShim.dylib"
clang recaulk/tests/c/security_trust.c "$tmp/libSecurityWrapper.dylib" \
    -Wl,-rpath,"$tmp" -framework CoreFoundation -framework Security -o "$tmp/trust"
"$tmp/trust" recaulk/tests/fixtures

if RECAULK_PREFIX="$tmp/absent" bash "$build" "$tmp" Security 2>"$tmp/error"; then exit 1; fi
grep -q 'build_recaulk.sh build' "$tmp/error"
RECAULK_PREFIX="$tmp/absent" bash "$build" "$tmp" CryptoKit
if LIBCXX_ARCHIVE="$tmp/absent" bash "$build" "$tmp" libc++ 2>"$tmp/error"; then exit 1; fi
grep -q LIBCXX_ARCHIVE "$tmp/error"
if [ -n "${LIBCXX_ARCHIVE:-}" ]; then
    cxx=${CXX22:-$(dirname "$LIBCXX_ARCHIVE")/../bin/clang++}
    "$cxx" --no-default-config -target x86_64-apple-macos10.9 -std=c++17 \
        -D_LIBCPP_DISABLE_AVAILABILITY -c "$tests/filesystem.cpp" -o "$tmp/filesystem.o"
    bash "$build" "$tmp" libc++
    clang "$tmp/filesystem.o" "$tmp/libcxxWrapper.dylib" -Xlinker -rpath -Xlinker "$tmp" -o "$tmp/filesystem"
    DYLD_PRINT_LIBRARIES=1 "$tmp/filesystem" "$tmp/a/b" >"$tmp/result" 2>"$tmp/images"
    grep -qx b "$tmp/result"
    grep -q 'libcxxWrapper.dylib' "$tmp/images"
    [ "$(grep -c '/libc++[.].*dylib' "$tmp/images")" = 1 ]
    grep -q '/usr/lib/libc++.1.dylib' "$tmp/images"
    "$PYTHON" "$tests/manifest.py" "$tmp" libc++
else
    echo "SKIP libc++ (set LIBCXX_ARCHIVE)"
fi
echo "wrapper tests passed"

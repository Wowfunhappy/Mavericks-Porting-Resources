# Using modern ICU on Mavericks

For x86_64 clients of the unversioned ICU C API, try the
[standalone ICU archive](https://github.com/Mavergreen/icu/releases)
first. No installer or system library replacement is needed. Keep the
source recipe below for other build requirements. See the
[build provenance](https://github.com/Mavergreen/icu/blob/main/PROVENANCE.md).

Download the macos-x86_64.tar.gz and SHA256SUMS from the same release
into a fresh directory. For example, with release 79.1-mavericks.13:

```sh
archive=icu-79.1-mavericks.13-macos-x86_64.tar.gz
awk -v f="$archive" '$2==f {print $1 "  " f}' SHA256SUMS |
    shasum -a 256 -c - && tar xzf "$archive"
```

Set ICU to the absolute path of the extracted icu-79.1-mavericks.13
directory and DRYDOCK_PREFIX to Drydock’s extracted directory. From
this repo on Mavericks run:

```sh
DRYDOCK_PREFIX="$DRYDOCK_PREFIX" sh tests/icu-wrapper.sh "$ICU"
```

With the above release and Drydock 0.14.0 the test printed
`ICU relocation passed`. It checked grapheme boundaries, list formatting
and number formatting beside CoreFoundation after moving the client and
library. This covers the fixture only.

## Try a copy of a port

1. Keep the original app intact. In a disposable copy, set INPUT to the
   loading executable or dylib. Inspect `otool -L "$INPUT"` for the exact
   dependency and required compatibility version. Compare it with
   `otool -L "$ICU/lib/libicucore.dylib"` (76.1.0 in the tested archive).
2. Run `"$DRYDOCK_PREFIX/bin/drydock-macho-rewrite" imports "$INPUT"`.
   Compare each symbol bound to that dependency with
   `nm -gU "$ICU/lib/libicucore.dylib"`. Stop if the report is incomplete,
   the required version is too high, a name is missing, or the app needs
   ICU C++ exports.
3. For an input loading /usr/lib/libicucore.A.dylib, choose a new output
   beside the input. Place the library beside the **loading image**, even
   when that image is a plugin. Use fresh destination names.

```sh
cp "$ICU/lib/libicucore.dylib" "$(dirname "$INPUT")/libicucoreWrapper.dylib"
echo 'dylib replace /usr/lib/libicucore.A.dylib @loader_path/libicucoreWrapper.dylib' |
    "$DRYDOCK_PREFIX/bin/drydock-macho-rewrite" "$INPUT" "$OUTPUT"
otool -L "$OUTPUT"
```

Confirm the output loads `@loader_path/libicucoreWrapper.dylib` and retains
the other expected dependencies. In the **disposable copy only**, put the
verified output at the original loading image’s path so the app actually
uses it. This applies to plugins and dylibs too.

```sh
mv "$OUTPUT" "$INPUT"
```

Check executable permissions and signing requirements before launching
the modified copy. Run the app’s actual text operations with DYLD_PRINT_LIBRARIES=1 and verify the
sibling loads. To roll back, discard the test copy.

## Inspect or contribute to Mavergreen ICU

The standalone walkthrough works without initializing any submodules.
For the build scripts and tests, run these commands from the repo root:

```sh
git submodule update --init icu
git -C icu rev-parse HEAD
grep -Fx _ubrk_clone icu/symbols.txt
```

To check the release against the checkout's required symbols, run:

```sh
sh icu/build/check-symbols.sh nm "$ICU/lib/libicucore.dylib" icu/symbols.txt
```

With the 79.1-mavericks.13 archive and the symbol list at 2465afd this printed
`symbols: 1138 required, all exported (1635 exported)`.
Use `icu/symbols.txt` for a quick lookup. Check the actual library with
`nm -gU` before ruling out a symbol.

To build without Shipyard, follow [ICU’s contributor instructions](https://github.com/Mavergreen/icu/blob/2465afda02149509a75a30036b11c2f99552b490/README.md#contributor-build).
Supply the ICU sources, clang22 and the 10.9 SDK. Use absolute paths for the
checkout and inputs, following the character restrictions in that guide. In `icu/`, run `make`, then `make test`.
Use `icu/out/` as the prefix for the same wrapper test. Run `make clean`
inside `icu/` to remove the build.

The submodule pin and downloaded archive can change independently. Record
both the checkout commit and release tag when reporting a mismatch.
See `icu/build/` and `icu/tests/` for reusable changes to contribute to
[Mavergreen/icu](https://github.com/Mavergreen/icu). Keep app-specific
rewrite instructions here.

## Alternative source build for the historical wrapper name

Two steps: build ICU 78 statically, then link a dylib that force-loads it.

## 1. Build ICU 78 statically

Source: upstream `unicode-org/icu` tag `release-78-*`, or `firefox-dynasty/intl/icu/source` which tracks upstream.

Key configure flags — the non-obvious ones:

- `--disable-renaming` — exports unversioned `u_foo` symbols instead of `u_foo_78`, matching Apple's libicucore ABI. **Required** for the wrapper's symbols to be picked up by code linked against the system libicucore.
- `--enable-static --disable-shared` — we link statically into the wrapper dylib.
- Disable tests/samples/extras/layout to keep the build tractable.

```sh
export CC=/path/to/clang-22
export CXX=/path/to/clang++-22
export CXXFLAGS="-std=c++17 -stdlib=libc++ -mmacosx-version-min=10.9"
export CFLAGS="-mmacosx-version-min=10.9"
export LDFLAGS="-stdlib=libc++"
./runConfigureICU macOS \
    --disable-renaming \
    --disable-tests --disable-samples \
    --disable-extras --disable-layout --disable-layoutex \
    --enable-static --disable-shared \
    --prefix="$ICU_BUILD/install"
make -j6
```

Output: `lib/libicuuc.a`, `lib/libicui18n.a`, `lib/libicudata.a`.

Note: `libicudata.a` sometimes lands in `source/stubdata/` instead of `source/lib/` if pkgdata didn't run — check both. A real data lib is ~15 MB; a stub is ~1 KB.

Takes ~20–40 min on typical hardware.

## 2. Link the wrapper dylib

```sh
clang++-22 -stdlib=libc++ \
  -dynamiclib \
  -install_name @loader_path/libicucoreWrapper.dylib \
  -compatibility_version 76.1 -current_version 76.1 \
  -mmacosx-version-min=10.9 \
  -Wl,-force_load,"$ICU_BUILD/lib/libicui18n.a" \
  -Wl,-force_load,"$ICU_BUILD/lib/libicuuc.a" \
  -Wl,-force_load,"$ICU_BUILD/lib/libicudata.a" \
  -Wl,-rpath,@loader_path \
  -L"$WRAPPERS_DIR" -lc++ \
  -o libicucoreWrapper.dylib
```

Non-obvious bits:

- `-force_load` on all three static libs — without it, only referenced symbols get pulled in and the dylib won't export the full ICU surface the host binary expects.
- `-stdlib=libc++` with a modern libc++ (LLVM 22's) — ICU 78 needs C++17 ABI that 10.9's libc++ can't provide; the wrapper must be paired with a modern libc++.1.dylib at `@loader_path`.
- `compatibility_version 76.1` — matches what modern binaries expect from libicucore.

## Verify

```sh
otool -L libicucoreWrapper.dylib          # deps only @loader_path/libc++
nm -g libicucoreWrapper.dylib | grep -c ' T _u'   # should be thousands
```

Smoke-test specific modern ICU symbols the host binary expects (e.g.
`ubrk_clone`, `ulistfmt_openForType`, `unumf_openForSkeletonAndLocale`).

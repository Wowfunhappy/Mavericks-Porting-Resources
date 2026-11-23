# vImage AVX2 workaround for Mavericks

This reusable, process-local compatibility library disables AVX2 dispatch in
Mavericks' vImage while leaving AVX2 available to the rest of the application.
It fixes the tested packed-8-bit colour-conversion corruption without converting
through a 16-bit intermediate or patching system frameworks.

Source: `vimage_no_avx2.c`. Build target: OS X 10.9, x86_64.

## Build and reuse

```sh
bash build.sh
```

Copy `build/libvimage-no-avx2.dylib` into the target app, then load it at startup:

```sh
DYLD_INSERT_LIBRARIES="/path/to/libvimage-no-avx2.dylib" /path/to/program
```

Preserve any existing injected libraries by joining their paths with `:`.
Alternatively, integrate the source into the project's compatibility library.
Run the initializer after vImage has initialized but before image operations
can cache their implementation choices. Do not toggle this setting during
concurrent image processing. WebKit needs initialization in each process that
does the conversion, not just the browser's parent process.

The code dynamically resolves the private exports `SetvImageVectorAvailable`
and `_get_cpu_capabilities`, clears Darwin's `kHasAVX2_0` bit (`0x20000000`), and
passes the resulting mask to vImage. It gates itself to Darwin 13 and skips the
change if the required exports are absent. This is a private ABI validated on
Mavericks, not a supported API for arbitrary macOS versions.

All vImage operations in that process may select a lower-instruction-set
implementation. Other frameworks and the CPU's reported capabilities remain
unchanged. Performance has not been benchmarked.

## Tests and diagnostics

```sh
bash test.sh
```

Tests exercise both `vImageBuffer_InitWithCGImage` and the direct converter APIs,
with RGBA8/BGRA8 destinations, seven source combinations, and eight image widths.
All 224 patched cases pass on the affected i7-4790K. The native controls fail
120 of 224 cases on that machine; exit 1 for those controls is expected.
Logs and patterned PNGs are written under `build/results`.

`VIMAGE_AVX2_TEST_MODE=baseline` passes the unchanged CPU capability mask for the
native control. Leave it unset during normal use. The library logs its selected
mode and system capability flags once per process at startup.

# Ex-Zodiac on Mavericks

**Game launch UNVERIFIED.** This historical recipe writes eight libraries
and replaces Contents/MacOS/Ex-Zodiac. Use a disposable copy with room
in its Mach-O header. Keep the pristine app for rollback. A failed final
file move can leave a partial set, and signing may need attention.

From the repo root, using the Apple command-line tools:

```sh
sh build_libsystem_wrapper.sh
sh tests/wrapper-inventory.sh
bash build_wrappers.sh "/path/to/copy/Ex-Zodiac.app"
```

The default bundle is Ex-Zodiac.app in the current directory.
SYSTEM_WRAPPER can select an existing one-file library with the correct
install name. To reproduce the old static link instead, set LEGACY_STATIC
to a preserved libMavericksLegacySupport.a. That route is UNVERIFIED.
INSTALL_NAME_TOOL overrides the historical mp-install_name_tool or the
system install_name_tool. Run only on a fresh copy, never on a running app.

## What stays in this recipe

Each row re-exports the framework or library in the first column.
The output ID and the corresponding rewritten dependency both start
with `@loader_path/`. These aliases differ from the framework-stubs
`@rpath` layout. [The export inventory](../tests/ex-zodiac.exports)
lists all direct names from the seven inline sources, including the
Objective-C metaclasses and the assembler aliases. For the eighth use
`nm -gU` on the chosen libSystemWrapper.dylib.

| Re-export | Inline source | Output | Reason to retain |
|---|---|---|---|
| CoreGraphics | cg_stubs.c | libCoreGraphicsWrapper.dylib | The shared wrapper also has the Metal-device query. Keep the model-based color names and five constants together here. |
| QuartzCore | qc_stubs.m | libQuartzCoreWrapper.dylib | This CAMetalLayer subclasses CALayer and has stored properties and transparent initialization. It cannot supply a drawable. |
| AppKit | appkit_stubs.m | libAppKitWrapper.dylib | Three constants, NSGridView and categories on NSWorkspace and NSAppearance. Accessibility answers and appearance selection are app assumptions. |
| CoreVideo | cv_stubs.c | libCoreVideoWrapper.dylib | The block-to-callback bridge copies its handler without a disposal mechanism. |
| CoreFoundation | cf_stubs.c | libCoreFoundationWrapper.dylib | A constructor populates the empty dictionary pointer. |
| libSystem.B.dylib | external | libSystemWrapper.dylib | Use the [one-file wrapper](../libsystem_wrapper_build.md). The dispatch alias experiment is excluded. |
| libc++.1.dylib | cxx_stubs.c | libcxxWrapper.dylib | Twelve aliases implement mutexes with pthread locks and sized deletes with free. Verify the caller’s storage layout before reuse. The shared C++ adapter uses a real archive. |
| libobjc.A.dylib | objc_stubs.c | libobjcWrapper.dylib | This local claim function calls a retain function. The shared shim has a different name and ownership behavior needs a consumer test. |

The inventory test builds a small client, checks a failed rewrite leaves
it intact, compares IDs, loads and direct exports, then runs the client.
Before retiring any entry, compare it on the game itself through launch,
rendering, display changes and exit with a fresh copy for each experiment.

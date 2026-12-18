# framework-stubs

Stub and wrapper dylibs that let binaries built for newer macOS load on 10.9.
Nothing here is tied to a particular project.

Three kinds:

- **stub** — the framework does not exist on 10.9 at all (CoreSpotlight,
  UserNotifications, AuthenticationServices). The dylib defines just the symbols
  real binaries bind, so dyld can complete the load. The classes do nothing.
- **wrapper** — the framework exists but its 10.9 copy lacks a symbol (AppKit's
  `NSHapticFeedbackManager`, Foundation's `NSFileProtectionComplete`). The dylib
  adds the missing symbol and **re-exports the real framework**, so everything
  else still resolves normally.
- **hand-written shim** — the framework is absent but the underlying capability
  is not, so the shim implements it for real. `CoreSpotlightStub.m` is one:
  `CSSearchableIndex` writes `.webloc` files into
  `~/Library/Caches/Metadata/<app>/`, where Spotlight indexes the file name and
  the Finder comment, so app content really is findable. A file whose header
  says "Hand-written" is never overwritten by the generator.

A generated stub class forwards unknown selectors to a no-op returning zero.
Declaring only the class is not enough: the first real call would abort the
process with "unrecognized selector".

Consumers repoint the binary's `LC_LOAD_DYLIB` at the stub/wrapper — placing it
beside the binary and referencing `@loader_path/<lib>` keeps the path shorter
than the `/System/...` one it replaces, so no header padding is needed.

## AppKit layout on Mavericks

A view holds its registered guides. A guide needs an invisible backing view
when a constraint uses it, so inspecting the subviews of a constrained view
can still reveal that extra view. Adding an unused guide leaves subviews
alone. First and last baseline anchors are distinct but both use Mavericks’
single baseline attribute.

To compare activation, anchor identity and guide ownership, run
`bash framework-stubs/tests/layout.sh path/to/libAppKitWrapper.dylib` on
Mavericks. Omit the argument on a modern Mac to test native AppKit.

## Regenerating

`frameworks.json` and the generated `*.m` come from scanning real binaries for
undefined symbols and the library each binds to (two-level namespace ordinals
name it exactly). Hand-written sources — currently `FoundationWrapper.m` — are
kept because a data constant can be reproduced exactly rather than stubbed.

Only ObjC class symbols are synthesised automatically. A missing C function is
reported, never invented: a no-op that returns the wrong answer is worse than a
link error. Put reusable implementations in Recaulk and add a behavior test.

## Build selected wrappers on Mavericks

From the repo root with the Apple command-line tools and Python 2.7 or 3:

    sh build_recaulk.sh build
    bash framework-stubs/build_stubs.sh "my wrappers" Security IOKit libobjc.A.dylib
    bash framework-stubs/tests/wrappers.sh

Set RECAULK_PREFIX to use an existing tree containing lib/librecaulk.a.
Set PYTHON to select an interpreter. A standalone stub such as CryptoKit
needs neither Recaulk nor a C++ archive. For the libc++ entry, also set
LIBCXX_ARCHIVE to a Mavericks-targeted libc++.a. The optional filesystem
test uses the corresponding Clang 22 driver at ../bin/clang++ relative to
the archive directory, or CXX22. The trust test uses the Recaulk checkout's
local fixtures and needs access to the system trust services.

A resolved name only establishes linkage. In particular, Recaulk reports
unsupported CMS timestamp policy and certificate transparency operations.
Its sec_trust_copy_ref and sec_protocol_metadata_access_ocsp_response
return NULL and false respectively. Check what the application requires.

Select names explicitly. The historical libSystem.B.dylib entry still
requires the retired legacy archive, so the all-entries build is incomplete.
See ../libsystem_wrapper_build.md for the separate one-file Recaulk helper.

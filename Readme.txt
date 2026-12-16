Warning: This repository consists almost entirely of AI generated code that a human has not reviewed.

Occasionally, I'll ask Claude to try to get modern macOS binaries working on Mac OS X 10.9 Mavericks. It succeeds surprisingly frequently. The first time it did this, I was really surprised, but it has worked several times now: https://github.com/Wowfunhappy/Celeste-64-Patched-For-Mavericks

When Claude succeeds, I ask it to identify anything it created which could be reused on a future project (which is usually almost everything), and save it back to this repo. Then, on future projects, I provide this repo to Claude as a starting point.

Recaulk

For missing APIs, see recaulk/README.md. On Mavericks with the Apple
command-line tools, run sh build_recaulk.sh build (or test). The helper
initializes a missing submodule. After pulling updates, run
  git submodule update --init recaulk
The build needs no Shipyard and writes to
.mavergreen-work/build/recaulk/out/. Use sh build_libsystem_wrapper.sh
for the historical libSystemWrapper.dylib name.

AVXEmu

The maintained emulator is the avxemu/ Git submodule:
https://github.com/mavergreen/avxemu
Initialize it with: git submodule update --init avxemu recaulk shipyard

On Mavericks with the Apple command-line tools installed:
  sh build_avxemu.sh build    # build libavxemu.dylib
  sh build_avxemu.sh test     # build and run upstream's CTest suite (default)
  sh build_avxemu.sh install  # test, then replace the sibling Mavericks Forever/public/claude dylib
An optional second argument to install selects another public directory.
To compare a current patched Claude executable under forced emulation:
  CLAUDE_BIN="$HOME/.local/bin/claude" .mavergreen-work/cache/shipyard/bin/shipyard-ctest --test-dir .mavergreen-work/build/avxemu -R '^claude-trampoline$' --output-on-failure

Setting CLAUDE_BIN for the entire suite also enables upstream's optional
claude-decode and claude-hardware scripts. They assume one __TEXT,__text section;
newer split-layout binaries such as 2.1.339 need their actual code section
extracted separately for those corpus checks. Also, patchdiff currently adds
the scanner's -1 rejection results into its patch count: on 2.1.337, excluding
629 rejected functions makes its count agree with all 31,060 valid F3-to-F0
changes. These are test-harness limitations; claude-trampoline runs the
executable directly.

Build products and downloaded tools stay under .mavergreen-work/. The helper
builds Recaulk with the Apple tools, then uses Shipyard and pinned Clang 22
to build AVXEmu. AVXEmu uses Recaulk's software FMA without CPU dispatch.
The finished dylib needs no separate Recaulk install.
The old avxemu/build.sh is replaced by this top-level helper.
AVXEMU_RECAULK_PREFIX can select an already-built Recaulk prefix to avoid
rebuilding that dependency.

The public Claude installer loads libavxemu.dylib only on CPUs without AVX2.
On an AVX2 development machine, the hardware oracles, injected faults and
forced-trampoline Claude tests exercise emulation, but cannot establish full
compatibility with a physical AVX1-only Mac. Upstream's threadtest skips on
AVX2 hardware; final application acceptance still requires the older CPU.

Mach-O tools (Drydock)

Run git submodule update --init drydock for the source and examples.
For new patches, see drydock/README.md for drydock-macho-rewrite recipes.
For ready-to-run tools on Mavericks, extract drydock-<version>-macos-universal.tar.gz
from https://github.com/Mavergreen/drydock/releases and put its bin
directory on PATH. Keep the files in bin together.

Drydock supplies compatibility commands named add_version_min, change_dylib,
fix_macho, patch_macho, rename_segment and retag_swift_classes. Call these
directly in place of compiling the old C files. See drydock/compat/README.md
for flag translations and behavior differences.

Unicode and formatting (ICU)

See icu_wrapper_build.md for the standalone release and a Drydock example.
For the build scripts, symbol list and tests, run git submodule update --init icu.

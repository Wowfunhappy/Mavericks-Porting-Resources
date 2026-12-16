Code kept in Mavericks Porting Resources is intended to be used across multiple projects. As such, assume any code you write will be reused elsewhere. This should affect the directory structure you choose as well as your code comments and other documentation.

## Where to start on Mavericks

| Problem | Start here |
| --- | --- |
| Wrong Mach-O load path or minimum OS version | Drydock. See “Mach-O tools (Drydock)” in [Readme.txt](Readme.txt) for binaries and examples. |
| Missing system API | Recaulk. Run `sh build_recaulk.sh build` from the repo root. For `libSystemWrapper.dylib`, see [the wrapper recipe](libsystem_wrapper_build.md). |
| Missing framework or Objective-C class | [Framework stubs and wrappers](framework-stubs/README.md) |
| Missing ICU symbols for Unicode or formatting | [ICU recipe](icu_wrapper_build.md) |
| Missing Swift runtime symbols | [Swift stubs](legacy-swift-stubs/) and [backdeployment helpers](swift-backdeploy/) |
| Unsupported AVX instructions | See “AVXEmu” in [Readme.txt](Readme.txt). |
| Incorrect vImage color conversion on AVX2 | [vImage without AVX2](vimage-no-avx2/README.md). |
| Example of adapting wrappers to one game | [Ex-Zodiac script](build_wrappers.sh). Check its paths and work on a copy of the app. |

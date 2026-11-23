/* Mavericks/x86_64 compatibility workaround using two non-public exports.
 * No system memory or executable code is patched. Call the setter once, before
 * image conversion: vImage caches some selected implementations on first use.
 */
#if !defined(__x86_64__)
#error This implementation has only been validated for Mavericks x86_64.
#endif
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/sysctl.h>

__attribute__((constructor)) static void select_vimage_dispatch(void)
{
    char release[64];
    size_t length = sizeof(release);
    if (sysctlbyname("kern.osrelease", release, &length, NULL, 0) != 0 ||
        strncmp(release, "13.", 3) != 0) {
        fprintf(stderr, "[vimage-dispatch] skipped: requires Mavericks\n");
        return;
    }
    void *vimage = dlopen("/System/Library/Frameworks/Accelerate.framework/Versions/A/Frameworks/vImage.framework/Versions/A/vImage", RTLD_NOW | RTLD_LOCAL);
    if (!vimage) {
        fprintf(stderr, "[vimage-dispatch] cannot load vImage: %s\n", dlerror());
        return;
    }
    typedef uint64_t (*get_caps_fn)(void);
    typedef void (*set_vector_fn)(uint32_t);
    get_caps_fn get_caps = (get_caps_fn)dlsym(RTLD_DEFAULT, "_get_cpu_capabilities");
    set_vector_fn set_vector = (set_vector_fn)dlsym(vimage, "SetvImageVectorAvailable");
    if (!get_caps || !set_vector) {
        fprintf(stderr, "[vimage-dispatch] required private exports unavailable\n");
        return;
    }
    uint64_t before = get_caps();
    uint32_t requested = (uint32_t)before;
    const char *mode = getenv("VIMAGE_AVX2_TEST_MODE");
    int baseline = mode && strcmp(mode, "baseline") == 0;
    /* Darwin capability bit, not CPUID leaf 7 EBX bit 5. */
    if (!baseline) requested &= ~UINT32_C(0x20000000);
    set_vector(requested);
    uint64_t after = get_caps();
    int os_avx2 = -1;
    length = sizeof(os_avx2);
    sysctlbyname("hw.optional.avx2_0", &os_avx2, &length, NULL, 0);
    fprintf(stderr, "[vimage-dispatch] mode=%s system-before=0x%llx requested-vImage=0x%x system-after=0x%llx hw.optional.avx2_0=%d\n",
        baseline ? "baseline" : "no-avx2", (unsigned long long)before,
        requested, (unsigned long long)after, os_avx2);
    /* Keep the framework loaded for the lifetime of the process. */
}

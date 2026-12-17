// Test one image at a time, including names provided by its re-exports.
#include <dlfcn.h>
#include <stdio.h>

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    void *image = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    if (!image) {
        fprintf(stderr, "%s\n", dlerror());
        return 2;
    }
    int missing = 0;
    for (int i = 2; i < argc; ++i) {
        if (argv[i][0] != '_') return 2;
        if (!dlsym(image, argv[i] + 1)) {
            puts(argv[i]);
            ++missing;
        }
    }
    fprintf(stderr, "%s: %d/%d resolved\n", argv[1], argc-2-missing, argc-2);
    return missing != 0;
}

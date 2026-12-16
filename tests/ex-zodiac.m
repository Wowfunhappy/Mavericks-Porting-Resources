// A tiny consumer of the app-specific exports. Run after rewriting its loads.
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <assert.h>
#include <dlfcn.h>

int main(void) {
    @autoreleasepool {
        void *(*metal)(CGDirectDisplayID) = dlsym(RTLD_DEFAULT, "CGDirectDisplayCopyCurrentMetalDevice");
        assert(metal && !metal(0));
        CFStringRef (*name)(CGColorSpaceRef) = dlsym(RTLD_DEFAULT, "CGColorSpaceGetName");
        CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
        assert(name && CFEqual(name(rgb), CFSTR("kCGColorSpaceSRGB")));
        CGColorSpaceRelease(rgb);
        CFDictionaryRef *empty = dlsym(RTLD_DEFAULT, "__NSDictionary0__");
        assert(empty && *empty && !CFDictionaryGetCount(*empty));
        assert(NSClassFromString(@"NSGridView"));
        assert([NSWorkspace instancesRespondToSelector:@selector(accessibilityDisplayShouldReduceMotion)]);
        Class layer = NSClassFromString(@"CAMetalLayer");
        assert(layer && [layer isSubclassOfClass:[CALayer class]]);
        assert([layer instancesRespondToSelector:@selector(nextDrawable)]);
        assert(dlsym(RTLD_DEFAULT, "CVDisplayLinkSetOutputHandler"));
        assert(dlsym(RTLD_DEFAULT, "objc_unsafeClaimAutoreleasedReturnValue"));
    }
    return 0;
}

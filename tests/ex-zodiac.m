// A tiny consumer of the app-specific exports. Run after rewriting its loads.
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <assert.h>
#include <dlfcn.h>

#include <pthread.h>

static void checkMutex(void *image, const char *type) {
    pthread_rwlock_t storage;
    const char *methods[] = {"C1", "4lock", "6unlock", "11lock_shared", "13unlock_shared"};
    for (int i = 0; i < 5; ++i) {
        char symbol[128];
        snprintf(symbol, sizeof symbol, "_ZNSt3__1%s%sEv", type, methods[i]);
        void (*call)(void *) = dlsym(image, symbol);
        assert(call);
        call(&storage);
    }
    assert(pthread_rwlock_destroy(&storage) == 0);
}

@interface NSAppearance (Test)
- (NSString *)bestMatchFromAppearancesWithNames:(NSArray *)names;
@end

int main(int argc, char **argv) {
    assert(argc == 2);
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
        NSArray *selectors = @[@"accessibilityDisplayShouldIncreaseContrast",
                               @"accessibilityDisplayShouldDifferentiateWithoutColor",
                               @"accessibilityDisplayShouldReduceTransparency",
                               @"accessibilityDisplayShouldReduceMotion",
                               @"accessibilityDisplayShouldInvertColors",
                               @"isVoiceOverEnabled", @"isSwitchControlEnabled"];
        NSWorkspace *workspace = [NSWorkspace sharedWorkspace];
        for (NSString *selector in selectors) {
            SEL sel = NSSelectorFromString(selector);
            assert([workspace respondsToSelector:sel]);
            BOOL (*query)(id, SEL) = (void *)[workspace methodForSelector:sel];
            assert(!query(workspace, sel));
        }
        NSAppearance *appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
        assert(([[appearance bestMatchFromAppearancesWithNames:@[@"first", @"other"]] isEqual:@"first"]));
        assert([[appearance bestMatchFromAppearancesWithNames:@[]] isEqual:@"NSAppearanceNameAqua"]);
        Class layer = NSClassFromString(@"CAMetalLayer");
        assert(layer && [layer isSubclassOfClass:[CALayer class]]);
        CALayer *view = [layer layer];
        assert(!view.opaque && CGColorEqualToColor(view.backgroundColor, CGColorGetConstantColor(kCGColorClear)));
        assert(![view performSelector:@selector(nextDrawable)]);
        [view setValue:@42 forKey:@"pixelFormat"];
        assert([[view valueForKey:@"pixelFormat"] isEqual:@42]);
        void *cxx = dlopen(argv[1], RTLD_NOW | RTLD_NOLOAD);
        assert(cxx);
        checkMutex(cxx, "19__shared_mutex_base");
        checkMutex(cxx, "18shared_timed_mutex");
        assert(dlsym(RTLD_DEFAULT, "CVDisplayLinkSetOutputHandler"));
        assert(dlsym(RTLD_DEFAULT, "objc_unsafeClaimAutoreleasedReturnValue"));
    }
    return 0;
}

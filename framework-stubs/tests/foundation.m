#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>

@interface NSString (Search)
- (BOOL)containsString:(NSString *)needle;
- (BOOL)localizedCaseInsensitiveContainsString:(NSString *)needle;
@end
@interface NSLocale (Codes)
- (NSString *)languageCode;
- (NSString *)countryCode;
@end

static BOOL existingSearch(id self, SEL cmd, NSString *needle) { return NO; }

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        BOOL custom = argc > 2;
        SEL search = @selector(containsString:);
        Method prefix = class_getInstanceMethod([NSString class], @selector(hasPrefix:));
        if (custom && !class_addMethod([NSString class], search, (IMP)existingSearch,
                                       method_getTypeEncoding(prefix)))
            return 2;
        void *image = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
        if (!image) { fprintf(stderr, "%s\n", dlerror()); return 1; }
        if (custom && [NSString instanceMethodForSelector:search] != (IMP)existingSearch) {
            fprintf(stderr, "Foundation wrapper replaced an existing method\n");
            return 1;
        }
        BOOL expectMatch = !custom;
        for (NSString *s in @[@"AbCé", [NSMutableString stringWithString:@"AbCé"]]) {
            if ([s containsString:@""] || [s localizedCaseInsensitiveContainsString:@""] ||
                [s localizedCaseInsensitiveContainsString:@"absent"] ||
                [s containsString:@"abc"] || ![s localizedCaseInsensitiveContainsString:@"abc"] ||
                [s containsString:@"e\u0301"] != expectMatch) {
                fprintf(stderr, "Unexpected NSString search result\n");
                return 1;
            }
        }
        NSLocale *locale = [NSLocale localeWithLocaleIdentifier:@"en_US"];
        if (![[locale languageCode] isEqual:@"en"] || ![[locale countryCode] isEqual:@"US"])
            return 1;
    }
    return 0;
}

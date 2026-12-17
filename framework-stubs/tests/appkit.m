#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>

@interface NSGraphicsContext (GraphicsPort)
- (CGContextRef)CGContext;
@end

static CGContextRef existingPort(id self, SEL cmd) { return NULL; }

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        BOOL custom = argc > 2;
        SEL port = @selector(CGContext);
        Class cls = [NSGraphicsContext class];
        if (custom && !class_addMethod(cls, port, (IMP)existingPort, "^{CGContext=}16@0:8"))
            return 2;
        void *wrapper = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
        if (!wrapper) {
            fprintf(stderr, "%s\n", dlerror());
            return 1;
        }
        if (custom && [cls instanceMethodForSelector:port] != (IMP)existingPort) {
            fprintf(stderr, "AppKit wrapper replaced an existing CGContext method\n");
            return 1;
        }
        NSRect (*convert)(NSView *, NSRect) = dlsym(wrapper, "NSAccessibilityFrameInView");
        NSRect input = NSMakeRect(3, 7, 23, 11);
        if (!convert || !NSEqualRects(convert(nil, input), input)) {
            fprintf(stderr, "Unexpected accessibility rectangle for a nil view\n");
            return 1;
        }
        if (![NSTextField respondsToSelector:@selector(wrappingLabelWithString:)] ||
            ![NSButton respondsToSelector:@selector(buttonWithTitle:image:target:action:)] ||
            ![NSImageView respondsToSelector:@selector(imageViewWithImage:)]) {
            fprintf(stderr, "Missing AppKit constructor group\n");
            return 1;
        }
        NSBitmapImageRep *bmp = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
            pixelsWide:7 pixelsHigh:9 bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
            colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        NSGraphicsContext *ctx = [NSGraphicsContext graphicsContextWithBitmapImageRep:bmp];
        if (![ctx graphicsPort] || [ctx CGContext] != (custom ? NULL : [ctx graphicsPort])) {
            fprintf(stderr, "Unexpected bitmap context\n");
            return 1;
        }
    }
    return 0;
}

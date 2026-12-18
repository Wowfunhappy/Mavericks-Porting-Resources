#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>
#include <math.h>

@interface NSColor (HSBClient)
+ (NSColor *)colorWithColorSpace:(NSColorSpace *)space hue:(CGFloat)h saturation:(CGFloat)s
                      brightness:(CGFloat)v alpha:(CGFloat)a;
@end

static NSColor *existingHSB(id self, SEL cmd, NSColorSpace *space, CGFloat h, CGFloat s, CGFloat v, CGFloat a) {
    return nil;
}

@interface NSGraphicsContext (GraphicsPort)
- (CGContextRef)CGContext;
@end

static CGContextRef existingPort(id self, SEL cmd) { return NULL; }

static NSLineBreakMode existingMode(id self, SEL cmd) { return NSLineBreakByClipping; }

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        BOOL custom = argc > 2;
        SEL hsb = @selector(colorWithColorSpace:hue:saturation:brightness:alpha:);
        if (custom && !class_addMethod(object_getClass([NSColor class]), hsb, (IMP)existingHSB,
                                       "@56@0:8@16d24d32d40d48"))
            return 2;
        SEL port = @selector(CGContext);
        Class cls = [NSGraphicsContext class];
        if (custom && !class_addMethod(cls, port, (IMP)existingPort, "^{CGContext=}16@0:8"))
            return 2;
        SEL mode = @selector(lineBreakMode);
        if (custom && !class_addMethod([NSTextField class], mode, (IMP)existingMode, "Q16@0:8"))
            return 2;
        // The full AppKit root also installs NSTableColumn's title accessor.
        Method title = class_getInstanceMethod([NSTableColumn class], @selector(title));
        IMP before = title ? method_getImplementation(title) : NULL;
        void *wrapper = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
        if (!wrapper) {
            fprintf(stderr, "%s\n", dlerror());
            return 1;
        }
        if (custom && [cls instanceMethodForSelector:port] != (IMP)existingPort) {
            fprintf(stderr, "AppKit wrapper replaced an existing CGContext method\n");
            return 1;
        }
        // Intel AppKit, Mavergreen/recaulk run 50286404502.
        NSColorSpace *space = [NSColorSpace sRGBColorSpace];
        NSColor *color = [NSColor colorWithColorSpace:space hue:.1 saturation:.8 brightness:.9 alpha:.7];
        if (custom ? color != nil : !color || color.colorSpace != space ||
            fabs(color.redComponent - .9) > 1e-8 || fabs(color.greenComponent - .612) > 1e-8 ||
            fabs(color.blueComponent - .18) > 1e-8 || fabs(color.alphaComponent - .7) > 1e-8) {
            fprintf(stderr, "Unexpected HSB color or existing implementation replaced\n");
            return 1;
        }
        if (!custom) {
            @try {
                (void)[NSColor colorWithColorSpace:[NSColorSpace genericGrayColorSpace]
                                               hue:0 saturation:1 brightness:1 alpha:1];
                fprintf(stderr, "Expected a non-RGB space to be rejected\n");
                return 1;
            } @catch (NSException *ex) {
                if (![ex.name isEqualToString:NSInvalidArgumentException]) return 1;
            }
        }
        title = class_getInstanceMethod([NSTableColumn class], @selector(title));
        if ((title ? method_getImplementation(title) : NULL) != before) {
            fprintf(stderr, "Unexpected NSTableColumn change after loading AppKit wrapper\n");
            return 1;
        }
        SEL selectors[] = { mode, @selector(setLineBreakMode:), @selector(usesSingleLineMode),
                            @selector(setUsesSingleLineMode:) };
        for (unsigned i = 0; i < 4; ++i) {
            Method control = class_getInstanceMethod([NSControl class], selectors[i]);
            Method field = class_getInstanceMethod([NSTextField class], selectors[i]);
            if (!control || !field || (custom && i == 0 ?
                method_getImplementation(field) != (IMP)existingMode : field != control)) {
                fprintf(stderr, "Unexpected text field implementation for %s\n", sel_getName(selectors[i]));
                return 1;
            }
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

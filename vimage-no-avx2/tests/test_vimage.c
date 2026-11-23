#include <Accelerate/Accelerate.h>
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef vImage_Error (*convert_fn)(vImage_Buffer *, vImage_CGImageFormat *,
    const CGFloat *, CGImageRef, vImage_Flags);

#ifdef TEST_BGRA_DEST
#define TEST_DESTINATION_INFO (kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little)
#else
#define TEST_DESTINATION_INFO kCGImageAlphaLast
#endif

static void save_png(const char *path, vImage_Buffer *buffer, CGColorSpaceRef space)
{
    CGDataProviderRef provider = CGDataProviderCreateWithData(NULL, buffer->data,
        buffer->rowBytes * buffer->height, NULL);
    CGImageRef image = CGImageCreate(buffer->width, buffer->height, 8, 32,
        buffer->rowBytes, space, TEST_DESTINATION_INFO, provider, NULL, false,
        kCGRenderingIntentDefault);
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL,
        (const UInt8 *)path, strlen(path), false);
    CGImageDestinationRef dest = CGImageDestinationCreateWithURL(url,
        CFSTR("public.png"), 1, NULL);
    if (dest) {
        CGImageDestinationAddImage(dest, image, NULL);
        if (!CGImageDestinationFinalize(dest)) abort();
        CFRelease(dest);
    }
    CFRelease(url);
    CGImageRelease(image);
    CGDataProviderRelease(provider);
}

int main(int argc, char **argv)
{
    if (argc != 2) return 2;
    void *handle = dlopen("/System/Library/Frameworks/Accelerate.framework/Accelerate", RTLD_NOW);
    convert_fn convert = (convert_fn)dlsym(handle, "vImageBuffer_InitWithCGImage");
#ifdef TEST_CONVERTER
    convert = TEST_CONVERTER;
#endif
    Dl_info symbol;
    if (!convert) return 3;
    if (dladdr((void *)convert, &symbol)) printf("Resolved converter: %s\n", symbol.dli_fname);
    CGColorSpaceRef device = CGColorSpaceCreateDeviceRGB();
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorSpaceRef generic = CGColorSpaceCreateWithName(kCGColorSpaceGenericRGB);
    CGColorSpaceRef gray = CGColorSpaceCreateWithName(kCGColorSpaceGenericGray);
    const size_t widths[] = {3, 15, 16, 17, 63, 255, 257, 1024};
    int failures = 0;
    for (int mode = 0; mode < 7; mode++)
    for (size_t wi = 0; wi < sizeof(widths)/sizeof(widths[0]); wi++) {
        size_t w = widths[wi], h = 129, stride = w * 4;
        unsigned char *input = malloc(stride * h);
        for (size_t y = 0; y < h; y++) for (size_t x = 0; x < w; x++) {
            unsigned char *p = input + y * stride + x * 4;
            p[0] = (x * 13 + y * 7) % 256;
            p[1] = (x * 3 + y * 19) % 256;
            p[2] = (x * 29 + y * 5) % 256;
            p[3] = (mode == 0 || mode >= 5) ? 32 + (x + y) % 224 : 255;
            if (mode == 6) for (int c = 0; c < 3; c++) p[c] = (p[c] * p[3] + 127) / 255;
        }
        size_t channels = mode == 4 ? 2 : mode == 3 ? 3 : 4;
        size_t sourceStride = w * channels;
        CGColorSpaceRef sourceSpace = mode == 4 ? gray : mode >= 2 ? generic : mode ? srgb : device;
        CGBitmapInfo sourceInfo = mode == 3 ? kCGImageAlphaNone :
            (mode == 1 || mode == 2 || mode == 6) ?
            kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little : kCGImageAlphaLast;
        CGDataProviderRef provider = CGDataProviderCreateWithData(NULL, input, stride * h, NULL);
        CGImageRef image = CGImageCreate(w, h, 8, channels * 8, sourceStride, sourceSpace,
            sourceInfo, provider, NULL, false, kCGRenderingIntentDefault);
        vImage_CGImageFormat format = {8, 32, device, TEST_DESTINATION_INFO,
            0, NULL, kCGRenderingIntentDefault};
        vImage_Buffer output = {NULL, 0, 0, 0};
        vImage_Error err = vImageBuffer_Init(&output, h, w, 32, kvImageNoFlags);
        if (err) return 4;
        memset(output.data, 0xcc, output.rowBytes * h);
        err = convert(&output, &format, NULL, image, kvImageNoAllocate);
        size_t mismatches = 0, changedPadding = 0;
        unsigned maximum = 0;
        for (size_t y = 0; y < h; y++) {
            unsigned char *row = (unsigned char *)output.data + y * output.rowBytes;
            for (size_t x = 0; x < stride; x++) {
                /* Identity mode has an exact known answer. In colour mode,
                 * compare selected pixels to independent 1x1 conversions. */
                unsigned expected = input[y * stride + x];
#ifdef TEST_BGRA_DEST
                size_t channel = x % 4;
                size_t pixel = y * stride + x - channel;
                if (channel < 3)
                    expected = (input[pixel + 2 - channel] * input[pixel + 3] + 127) / 255;
#endif
                unsigned d = mode ? 0 : abs((int)row[x] - (int)expected);
                mismatches += d != 0;
                if (d > maximum) maximum = d;
            }
            for (size_t x = stride; x < output.rowBytes; x++) changedPadding += row[x] != 0xcc;
        }
        if (mode && !err) {
            for (size_t y = 0; y < h; y += 17) for (size_t x = 0; x < w; x += (w / 29 + 1)) {
                CGDataProviderRef oneProvider = CGDataProviderCreateWithData(NULL,
                    input + y * sourceStride + x * channels, channels, NULL);
                CGImageRef oneImage = CGImageCreate(1, 1, 8, channels * 8, channels, sourceSpace,
                    sourceInfo, oneProvider, NULL, false, kCGRenderingIntentDefault);
                vImage_Buffer one = {NULL, 0, 0, 0};
                vImageBuffer_Init(&one, 1, 1, 32, kvImageNoFlags);
                vImage_Error oneErr = convert(&one, &format, NULL, oneImage, kvImageNoAllocate);
                if (oneErr) abort();
                for (size_t c = 0; c < 4; c++) {
                    unsigned char actual = ((unsigned char *)output.data)[y * output.rowBytes + x * 4 + c];
                    unsigned d = abs((int)actual - ((unsigned char *)one.data)[c]);
                    mismatches += d != 0;
                    if (d > maximum) maximum = d;
                }
                free(one.data);
                CGImageRelease(oneImage);
                CGDataProviderRelease(oneProvider);
            }
        }
        printf("mode=%d width=%zu rowBytes=%zu status=%ld mismatchedBytes=%zu maxError=%u paddingChanges=%zu\n",
            mode, w,
            output.rowBytes, (long)err, mismatches, maximum, changedPadding);
        if (err || maximum > 1) failures++;
        if (w == 1024) {
            char path[1024];
            snprintf(path, sizeof(path), "%s-%d.png", argv[1], mode);
            save_png(path, &output, device);
        }
        free(output.data);
        CGImageRelease(image);
        CGDataProviderRelease(provider);
        free(input);
    }
    CGColorSpaceRelease(device);
    CGColorSpaceRelease(srgb);
    CGColorSpaceRelease(generic);
    CGColorSpaceRelease(gray);
    return failures ? 1 : 0;
}

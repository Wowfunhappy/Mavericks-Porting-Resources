/* Test WebKit's converter APIs against the same patterned CGImage fixtures.
 * Compile with TEST_BGRA_DEST to request premultiplied BGRA8 output.
 */
#include <Accelerate/Accelerate.h>
#include <CoreGraphics/CoreGraphics.h>

static vImage_Error direct_converter(vImage_Buffer *destination,
    vImage_CGImageFormat *format, const CGFloat *background,
    CGImageRef image, vImage_Flags flags)
{
    vImage_CGImageFormat sourceFormat = {
        (uint32_t)CGImageGetBitsPerComponent(image),
        (uint32_t)CGImageGetBitsPerPixel(image), CGImageGetColorSpace(image),
        CGImageGetBitmapInfo(image), 0, CGImageGetDecode(image),
        CGImageGetRenderingIntent(image)
    };
    CFDataRef data = CGDataProviderCopyData(CGImageGetDataProvider(image));
    if (!data) return kvImageMemoryAllocationError;
    vImage_Buffer source = {(void *)CFDataGetBytePtr(data),
        CGImageGetHeight(image), CGImageGetWidth(image), CGImageGetBytesPerRow(image)};
    vImage_Error error = kvImageNoError;
    vImageConverterRef converter = vImageConverter_CreateWithCGImageFormat(
        &sourceFormat, format, background, kvImageNoFlags, &error);
    if (converter) {
        error = vImageConvert_AnyToAny(converter, &source, destination, NULL,
            flags & kvImageDoNotTile);
        vImageConverter_Release(converter);
    }
    CFRelease(data);
    return error;
}

#define TEST_CONVERTER direct_converter
#include "test_vimage.c"

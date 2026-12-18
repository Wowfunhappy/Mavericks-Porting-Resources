#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <stdio.h>

// Compare string contents across framework images. The names and values
// were measured on Intel macOS 15.8.3 in Mavergreen/recaulk run 50207399507.
static int check(void *image, const char *name, CFStringRef expected) {
    const CFStringRef *slot = dlsym(image, name);
    if (slot && *slot && CFGetTypeID(*slot) == CFStringGetTypeID() && CFEqual(*slot, expected))
        return 0;
    fprintf(stderr, "Missing or incorrect string for %s\n", name);
    return 1;
}

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    int errors = 0;
    void *appkit = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    if (!appkit) { fprintf(stderr, "%s\n", dlerror()); return 2; }
    errors += check(appkit, "NSCollectionElementKindSectionFooter", CFSTR("UICollectionElementKindSectionFooter"));
    errors += check(appkit, "NSCollectionElementKindSectionHeader", CFSTR("UICollectionElementKindSectionHeader"));
    errors += check(appkit, "NSImageNameTouchBarCommunicationAudioTemplate", CFSTR("NSTouchBarCommunicationAudioTemplate"));
    errors += check(appkit, "NSImageNameTouchBarCommunicationVideoTemplate", CFSTR("NSTouchBarCommunicationVideoTemplate"));
    errors += check(appkit, "NSImageNameTouchBarPauseTemplate", CFSTR("NSTouchBarPauseTemplate"));
    errors += check(appkit, "NSImageNameTouchBarPlayTemplate", CFSTR("NSTouchBarPlayTemplate"));
    errors += check(appkit, "NSImageNameTouchBarRecordStopTemplate", CFSTR("NSTouchBarRecordStopTemplate"));
    errors += check(appkit, "NSImageNameTouchBarSearchTemplate", CFSTR("NSTouchBarSearchTemplate"));
    errors += check(appkit, "NSTextListMarkerDecimal", CFSTR("{decimal}"));
    errors += check(appkit, "NSTextListMarkerDisc", CFSTR("{disc}"));
    errors += check(appkit, "NSTouchBarItemIdentifierFlexibleSpace", CFSTR("NSTouchBarItemIdentifierFlexibleSpace"));
    errors += check(appkit, "NSTouchBarItemIdentifierOtherItemsProxy", CFSTR("NSTouchBarItemIdentifierOtherItemsProxy"));
    void *av = dlopen(argv[2], RTLD_NOW | RTLD_LOCAL);
    if (!av) { fprintf(stderr, "%s\n", dlerror()); return 2; }
    errors += check(av, "AVAudioApplicationInputMuteStateChangeNotification", CFSTR("AVAudioApplicationInputMuteStateChangeNotification"));
    errors += check(av, "AVCaptureDeviceTypeBuiltInWideAngleCamera", CFSTR("AVCaptureDeviceTypeBuiltInWideAngleCamera"));
    errors += check(av, "AVCaptureDeviceTypeContinuityCamera", CFSTR("AVCaptureDeviceTypeContinuityCamera"));
    errors += check(av, "AVCaptureDeviceTypeDeskViewCamera", CFSTR("AVCaptureDeviceTypeDeskViewCamera"));
    errors += check(av, "AVCaptureDeviceTypeExternal", CFSTR("AVCaptureDeviceTypeExternal"));
    errors += check(av, "AVCaptureDeviceTypeExternalUnknown", CFSTR("AVCaptureDeviceTypeExternal"));
    errors += check(av, "AVCaptureSessionInterruptionEndedNotification", CFSTR("AVCaptureSessionInterruptionEndedNotification"));
    errors += check(av, "AVCaptureSessionWasInterruptedNotification", CFSTR("AVCaptureSessionWasInterruptedNotification"));
    errors += check(av, "AVVideoAllowFrameReorderingKey", CFSTR("AllowFrameReordering"));
    errors += check(av, "AVVideoCodecTypeH264", CFSTR("avc1"));
    errors += check(av, "AVVideoCodecTypeHEVC", CFSTR("hvc1"));
    errors += check(av, "AVVideoExpectedSourceFrameRateKey", CFSTR("ExpectedFrameRate"));
    errors += check(av, "AVVideoH264EntropyModeCABAC", CFSTR("CABAC"));
    errors += check(av, "AVVideoH264EntropyModeKey", CFSTR("H264EntropyMode"));
    return errors != 0;
}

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
    if (argc != 8) return 2;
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
    // Intel macOS 15.8.3, Mavergreen/recaulk run 50256365601.
    void *foundation = dlopen(argv[3], RTLD_NOW | RTLD_LOCAL);
    if (!foundation) { fprintf(stderr, "%s\n", dlerror()); return 2; }
    errors += check(foundation, "NSFileProtectionComplete", CFSTR("NSFileProtectionComplete"));
    errors += check(foundation, "NSPresentationIntentAttributeName", CFSTR("NSPresentationIntent"));
    void *quartzcore = dlopen(argv[4], RTLD_NOW | RTLD_LOCAL);
    if (!quartzcore) { fprintf(stderr, "%s\n", dlerror()); return 2; }
    errors += check(quartzcore, "kCACornerCurveCircular", CFSTR("circular"));
    errors += check(quartzcore, "kCACornerCurveContinuous", CFSTR("continuous"));
    errors += check(quartzcore, "kCAFilterDivideBlendMode", CFSTR("divideBlendMode"));
    void *videotoolbox = dlopen(argv[5], RTLD_NOW | RTLD_LOCAL);
    if (!videotoolbox) { fprintf(stderr, "%s\n", dlerror()); return 2; }
    errors += check(videotoolbox, "kVTCompressionPropertyKey_BaseLayerFrameRateFraction", CFSTR("BaseLayerFrameRateFraction"));
    errors += check(videotoolbox, "kVTCompressionPropertyKey_MaxAllowedFrameQP", CFSTR("MaxAllowedFrameQP"));
    errors += check(videotoolbox, "kVTEncodeFrameOptionKey_BaseFrameQP", CFSTR("BaseFrameQP"));
    errors += check(videotoolbox, "kVTVideoEncoderSpecification_EnableLowLatencyRateControl", CFSTR("EnableLowLatencyRateControl"));
    void *authenticationservices = dlopen(argv[6], RTLD_NOW | RTLD_LOCAL);
    if (!authenticationservices) { fprintf(stderr, "%s\n", dlerror()); return 2; }
    errors += check(authenticationservices, "ASAuthorizationPublicKeyCredentialAttestationKindDirect", CFSTR("direct"));
    errors += check(authenticationservices, "ASAuthorizationPublicKeyCredentialResidentKeyPreferenceRequired", CFSTR("required"));
    errors += check(authenticationservices, "ASAuthorizationPublicKeyCredentialUserVerificationPreferenceRequired", CFSTR("required"));
    void *usernotifications = dlopen(argv[7], RTLD_NOW | RTLD_LOCAL);
    if (!usernotifications) { fprintf(stderr, "%s\n", dlerror()); return 2; }
    errors += check(usernotifications, "UNNotificationDefaultActionIdentifier", CFSTR("com.apple.UNNotificationDefaultActionIdentifier"));
    errors += check(usernotifications, "UNNotificationDismissActionIdentifier", CFSTR("com.apple.UNNotificationDismissActionIdentifier"));
    return errors != 0;
}

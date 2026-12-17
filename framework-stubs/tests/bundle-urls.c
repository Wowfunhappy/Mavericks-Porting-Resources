#include <CoreServices/CoreServices.h>
#include <stdio.h>

extern CFArrayRef LSCopyApplicationURLsForBundleIdentifier(CFStringRef, CFErrorRef *);

int main(void) {
    CFErrorRef marker = CFErrorCreate(NULL, CFSTR("marker"), 1, NULL);
    CFErrorRef error = marker;
    CFArrayRef urls = LSCopyApplicationURLsForBundleIdentifier(CFSTR("com.apple.finder"), &error);
    if (!marker || !urls || !CFArrayGetCount(urls) || error != marker) {
        fprintf(stderr, "Finder lookup must succeed and leave the error slot alone\n");
        return 1;
    }
    CFRelease(urls);
    CFRelease(marker);

    error = NULL;
    urls = LSCopyApplicationURLsForBundleIdentifier(CFSTR("invalid.example.no-such-app"), &error);
    if (urls || !error || !CFEqual(CFErrorGetDomain(error), kCFErrorDomainOSStatus) ||
        CFErrorGetCode(error) != kLSApplicationNotFoundErr) {
        fprintf(stderr, "Missing app must report kLSApplicationNotFoundErr\n");
        return 1;
    }
    CFRelease(error);
    return 0;
}

#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <IOKit/IOKitLib.h>
#include <assert.h>
#include <dlfcn.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        assert(argc == 4);
        void *io = dlopen(argv[1], RTLD_NOW);
        void *sec = dlopen(argv[2], RTLD_NOW);
        void *objc = dlopen(argv[3], RTLD_NOW);
        assert(io && sec && objc);
        mach_port_t *port = dlsym(io, "kIOMainPortDefault");
        assert(port && *port == kIOMasterPortDefault);

        OSStatus (*timestamps)(SecTrustRef, CFArrayRef) =
            dlsym(sec, "SecTrustSetSignedCertificateTimestamps");
        OSStatus (*timestamp)(void *, void *, size_t, CFAbsoluteTime *) =
            dlsym(sec, "CMSDecoderCopySignerTimestampWithPolicy");
        bool (*ocsp)(void *, bool (^)(void *)) =
            dlsym(sec, "sec_protocol_metadata_access_ocsp_response");
        SecTrustRef (*trust)(void *) = dlsym(sec, "sec_trust_copy_ref");
        CFAbsoluteTime t = 1;
        assert(timestamps && timestamps(NULL, NULL) == errSecUnimplemented);
        assert(timestamp && timestamp(NULL, NULL, 0, &t) == errSecUnimplemented && !t);
        assert(ocsp && !ocsp(NULL, NULL));
        assert(trust && !trust(NULL));

        id (*init)(id *, id) = dlsym(objc, "objc_initWeak");
        void (*destroy)(id *) = dlsym(objc, "objc_destroyWeak");
        assert(init && destroy);
        id owner = [NSObject new], slot;
        assert(init(&slot, owner) == owner && slot == owner);
        [owner release];
        assert(slot == nil);
        destroy(&slot);
    }
    return 0;
}

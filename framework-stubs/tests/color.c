#include <CoreFoundation/CoreFoundation.h>
#include <assert.h>

extern CFStringRef CVColorPrimariesGetStringForIntegerCodePoint(int);

int main(void) {
    assert(!CVColorPrimariesGetStringForIntegerCodePoint(2));
    CFStringRef value = CVColorPrimariesGetStringForIntegerCodePoint(3);
    assert(value && CFEqual(value, CFSTR("ColorPrimaries#3")));
    return 0;
}

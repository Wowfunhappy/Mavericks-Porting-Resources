// Exercise the C ABI beside CoreFoundation, which may load Apple's ICU.
#include <CoreFoundation/CoreFoundation.h>
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <unicode/ubrk.h>
#include <unicode/ulistformatter.h>
#include <unicode/unumberformatter.h>

int main(void) {
    assert(CFStringGetLength(CFSTR("abc")) == 3);
    UErrorCode err = U_ZERO_ERROR;
    const UChar text[] = {'a', 0x301, 'b'};
    UBreakIterator *it = ubrk_open(UBRK_CHARACTER, "en", text, 3, &err);
    assert(U_SUCCESS(err));
    UBreakIterator *copy = ubrk_clone(it, &err);
    assert(U_SUCCESS(err) && ubrk_next(copy) == 2 && ubrk_next(copy) == 3);
    ubrk_close(copy);
    ubrk_close(it);

    UListFormatter *list = ulistfmt_openForType("en", ULISTFMT_TYPE_AND, ULISTFMT_WIDTH_WIDE, &err);
    assert(U_SUCCESS(err));
    const UChar *items[] = {text, text + 2};
    const int32_t lengths[] = {1, 1};
    UChar buf[32];
    int32_t n = ulistfmt_format(list, items, lengths, 2, buf, 32, &err);
    const UChar expected[] = {'a',' ','a','n','d',' ','b'};
    assert(U_SUCCESS(err) && n == 7 && !memcmp(buf, expected, sizeof expected));
    ulistfmt_close(list);

    const UChar skeleton[] = {0};
    UNumberFormatter *fmt = unumf_openForSkeletonAndLocale(skeleton, 0, "en", &err);
    UFormattedNumber *result = unumf_openResult(&err);
    assert(U_SUCCESS(err));
    unumf_formatInt(fmt, 42, result, &err);
    n = unumf_resultToString(result, buf, 32, &err);
    assert(U_SUCCESS(err) && n == 2 && buf[0] == '4' && buf[1] == '2');
    unumf_closeResult(result);
    unumf_close(fmt);
    puts("ICU: grapheme boundaries, list and number formatting passed");
    return 0;
}

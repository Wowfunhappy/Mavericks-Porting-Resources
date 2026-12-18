#import <Cocoa/Cocoa.h>
#include <dlfcn.h>
#include <stdio.h>
#if __MAC_OS_X_VERSION_MAX_ALLOWED < 101100
@interface NSObject (LayoutProbe)
- (id)widthAnchor;
- (id)safeAreaLayoutGuide;
+ (void)activateConstraints:(NSArray *)constraints;
+ (void)deactivateConstraints:(NSArray *)constraints;
- (id)heightAnchor;
- (id)firstBaselineAnchor;
- (id)lastBaselineAnchor;
- (id)constraintEqualToAnchor:(id)other;
- (id)constraintEqualToConstant:(CGFloat)c;
- (void)setActive:(BOOL)flag;
- (BOOL)isActive;
- (void)addLayoutGuide:(id)guide;
- (void)removeLayoutGuide:(id)guide;
- (id)owningView;
- (void)setOwningView:(id)owner;
- (NSArray *)layoutGuides;
@end
#endif
static int has(NSView *v, NSLayoutConstraint *c) {
    return [v.constraints indexOfObjectIdenticalTo:c] != NSNotFound;
}
static void activate(NSLayoutConstraint *c, const char *label) {
    @try {
        [c setActive:YES];
        printf("EDGE %s active=%d\n", label, [c isActive]);
    } @catch (NSException *ex) {
        printf("EDGE %s exception=%s\n", label, ex.name.UTF8String);
    }
}
static void edge(void) {
    NSView *root = [NSView new], *a = [NSView new], *b = [NSView new], *nest = [NSView new];
    [root addSubview:nest];
    [nest addSubview:a];
    [nest addSubview:b];
    printf("EDGE anchor same=%d axes=%d items=%d baselines=%d\n", [a widthAnchor] == [a widthAnchor],
           [a widthAnchor] != [a heightAnchor], [a widthAnchor] != [b widthAnchor],
           [a firstBaselineAnchor] != [a lastBaselineAnchor]);
    NSLayoutConstraint *single = [[a widthAnchor] constraintEqualToConstant:15];
    [single setActive:YES];
    [single setActive:YES];
    printf("EDGE single active=%d own=%d\n", [single isActive], has(a, single));
    [single setActive:NO];
    [single setActive:NO];
    printf("EDGE single-off active=%d own=%d\n", [single isActive], has(a, single));
    NSLayoutConstraint *c = [[a widthAnchor] constraintEqualToAnchor:[b widthAnchor]];
    [root addConstraint:c];
    printf("EDGE legacy active=%d root=%d\n", [c isActive], has(root, c));
    [c setActive:NO];
    printf("EDGE legacy-off active=%d root=%d\n", [c isActive], has(root, c));
    if (has(root, c))
        [root removeConstraint:c];
    [c setActive:YES];
    printf("EDGE pair active=%d nested=%d\n", [c isActive], has(nest, c));
    [b removeFromSuperview];
    printf("EDGE detach active=%d nested=%d\n", [c isActive], has(nest, c));
    [root addSubview:b];
    [c setActive:YES];
    printf("EDGE move active=%d root=%d\n", [c isActive], has(root, c));
    [c setActive:NO];
    [b removeFromSuperview];
    activate(c, "unrelated");
    id g = [NSClassFromString(@"NSLayoutGuide") new];
    [root addLayoutGuide:g];
    [root addLayoutGuide:g];
    printf("EDGE guide same=%d owner=%d count=%ld extra=%ld\n", [g widthAnchor] == [g widthAnchor],
           [g owningView] == root,
           (long)([root respondsToSelector:@selector(layoutGuides)] ? [root layoutGuides].count : 99),
           (long)root.subviews.count - 1);
    NSLayoutConstraint *gc = [[g widthAnchor] constraintEqualToConstant:15];
    activate(gc, "guide-on");
    printf("EDGE guide-root=%d\n", has(root, gc));
    [root removeLayoutGuide:g];
    printf("EDGE guide-off active=%d owner=%d\n", [gc isActive], [g owningView] != nil);
    activate(gc, "detached-guide");
    __weak id weakGuide = nil;
    __weak NSView *weakOwner = nil;
    @autoreleasepool {
        NSView *owner = [NSView new];
        weakOwner = owner;
        @autoreleasepool {
            id other = [NSClassFromString(@"NSLayoutGuide") new];
            weakGuide = other;
            [owner addLayoutGuide:other];
        }
        printf("EDGE retained=%d owner=%d\n", weakGuide != nil, [weakGuide owningView] == owner);
    }
    printf("EDGE released=%d owner-released=%d\n", weakGuide == nil, weakOwner == nil);
}

static void move(void) {
    NSView *a = [NSView new], *b = [NSView new];
    id g = [NSClassFromString(@"NSLayoutGuide") new];
    __weak id held;
    @autoreleasepool {
        held = [a widthAnchor];
    }
    printf("EDGE cached=%d\n", held != nil);
    [a addLayoutGuide:g];
    __weak NSView *weakView;
    id anchor;
    @autoreleasepool {
        NSView *v = [NSView new];
        weakView = v;
        anchor = [v widthAnchor];
    }
    printf("EDGE anchor-retains=%d anchor=%d\n", weakView != nil, anchor != nil);
    NSLayoutConstraint *gc = [[g widthAnchor] constraintEqualToConstant:15];
    [gc setActive:YES];
    [a removeLayoutGuide:g];
    [b addLayoutGuide:g];
    printf("EDGE moved a=%lu b=%lu owned=%d active=%d\n", (unsigned long)[a layoutGuides].count,
           (unsigned long)[b layoutGuides].count, [g owningView] == b, [gc isActive]);
    [gc setActive:YES];
    printf("EDGE reactivate=%d host=%d\n", [gc isActive], has(b, gc));
    [g setOwningView:a];
    printf("EDGE setter a=%lu b=%lu owned=%d active=%d\n", (unsigned long)[a layoutGuides].count,
           (unsigned long)[b layoutGuides].count, [g owningView] == a, [gc isActive]);
}

static void manual(void) {
    NSView *root = [NSView new], *a = [NSView new];
    [root addSubview:a];
    id g = [NSClassFromString(@"NSLayoutGuide") new];
    [root addLayoutGuide:g];
    NSLayoutConstraint *c = [[g widthAnchor] constraintEqualToAnchor:[a widthAnchor]];
    @try {
        [root addConstraint:c];
        printf("EDGE manual active=%d host=%d\n", [c isActive], has(root, c));
        [root removeConstraint:c];
    } @catch (NSException *ex) {
        printf("EDGE manual exception=%s\n", ex.name.UTF8String);
    }
    [NSLayoutConstraint activateConstraints:@[ c ]];
    printf("EDGE array active=%d host=%d\n", [c isActive], has(root, c));
    [NSLayoutConstraint deactivateConstraints:@[ c ]];
    printf("EDGE array-off active=%d host=%d\n", [c isActive], has(root, c));
    [root removeLayoutGuide:g];
    id safe = [a safeAreaLayoutGuide];
    printf("EDGE safe owner=%d same=%d\n", [safe owningView] == a, safe == [a safeAreaLayoutGuide]);
}

static void registration(BOOL setOwner) {
    NSView *a = [NSView new], *b = [NSView new];
    id g = [NSClassFromString(@"NSLayoutGuide") new];
    [b addLayoutGuide:g];
    if (setOwner) [g setOwningView:a];
    [a addLayoutGuide:g];
    printf("EDGE register a=%lu b=%lu owned=%d\n", (unsigned long)[a layoutGuides].count,
           (unsigned long)[b layoutGuides].count, [g owningView] == a);
    [a removeLayoutGuide:g];
    printf("EDGE unregister a=%lu b=%lu owned=%d\n", (unsigned long)[a layoutGuides].count,
           (unsigned long)[b layoutGuides].count, [g owningView] != nil);
}

static void direct(void) {
    NSView *a = [NSView new];
    id g = [NSClassFromString(@"NSLayoutGuide") new];
    [g setOwningView:a];
    NSLayoutConstraint *c = [[g widthAnchor] constraintEqualToConstant:15];
    [c setActive:YES];
    [a removeLayoutGuide:g];
    printf("DIRECT owner=%d installed=%d subviews=%lu\n", [g owningView] != nil, has(a,c),
           (unsigned long)a.subviews.count);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc > 1 && !dlopen(argv[1], RTLD_LOCAL | RTLD_NOW)) {
            fprintf(stderr, "%s\n", dlerror());
            return 2;
        }
        edge();
        move();
        manual();
        registration(YES);
        registration(NO);
        direct();
    }
}

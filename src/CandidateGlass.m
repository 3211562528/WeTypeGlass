#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
static void (*setContent)(NSWindow *, SEL, NSView *);
static void (*updateLayer)(NSView *, SEL);
static Class panelClass, candidateClass;
static const char previousStyle, inTransition, ownedWrapper;
static Class itemClass;
static Ivar selectionField, wordField;
static void (*itemLayout)(NSView *, SEL);

static const char maskKey, toneKey;
static void updateTone(NSTextField *label, BOOL compact) {
  NSAttributedString *value = label.attributedStringValue;
  if (!value.length)
    return;
  NSColor *target = [NSColor colorWithSRGBRed:36 / 255.0
                                        green:36 / 255.0
                                         blue:36 / 255.0
                                        alpha:1];
  NSColor *source = objc_getAssociatedObject(label, &toneKey);
  __block NSMutableAttributedString *changed = nil;
  [value
      enumerateAttribute:NSForegroundColorAttributeName
                 inRange:NSMakeRange(0, value.length)
                 options:0
              usingBlock:^(id attr, NSRange range, BOOL *stop) {
                NSColor *color = attr ?: label.textColor;
                if (![color isKindOfClass:NSColor.class])
                  return;
                NSColor *replacement = nil;
                if ([color isEqual:target]) {
                  if (!compact && source)
                    replacement = source;
                } else if (compact) {
                  NSColor *c =
                      [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
                  if (!c ||
                      (fabs(c.redComponent - 36 / 255.) < .003 &&
                       c.alphaComponent > .999) ||
                      c.alphaComponent < 0.5 || c.redComponent > 0.50 ||
                      fabs(c.redComponent - c.greenComponent) > 0.08 ||
                      fabs(c.redComponent - c.blueComponent) > 0.08)
                    return;
                  objc_setAssociatedObject(label, &toneKey, color,
                                           OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                  replacement = target;
                }
                if (!replacement)
                  return;
                if (!changed)
                  changed = [value mutableCopy];
                [changed addAttribute:NSForegroundColorAttributeName
                                value:replacement
                                range:range];
              }];
  if (changed)
    label.attributedStringValue = changed;
  if (!compact && source)
    objc_setAssociatedObject(label, &toneKey, nil,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static const char watchKey;
@interface WT697WordObserver : NSObject
@property(nonatomic) BOOL writing;
@property(nonatomic) BOOL active;
@end
@implementation WT697WordObserver
- (void)observeValueForKeyPath:(NSString *)key
                      ofObject:(id)object
                        change:(NSDictionary *)change
                       context:(void *)context {
  if (!self.active || self.writing || !NSThread.isMainThread)
    return;
  self.writing = YES;
  @try {
    updateTone(object, YES);
  } @finally {
    self.writing = NO;
  }
}
@end
static void styleWord(NSTextField *label, BOOL active) {
  WT697WordObserver *observer = objc_getAssociatedObject(label, &watchKey);
  if (!observer) {
    observer = [WT697WordObserver new];
    objc_setAssociatedObject(label, &watchKey, observer,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [label addObserver:observer
            forKeyPath:@"attributedStringValue"
               options:0
               context:NULL];
  }
  observer.active = active;
  if (observer.writing)
    return;
  observer.writing = YES;
  @try {
    updateTone(label, active);
  } @finally {
    observer.writing = NO;
  }
}
static void roundSelection(NSView *item) {
  if (!selectionField || ![item isMemberOfClass:itemClass])
    return;
  NSView *root = item;
  while (root && !objc_getAssociatedObject(root, &ownedWrapper))
    root = root.superview;
  if (!root)
    return;
  BOOL compact = fabs(NSHeight(root.window.contentView.bounds) - 32) < 0.5;
  BOOL light = ![[item.effectiveAppearance bestMatchFromAppearancesWithNames:@[
    NSAppearanceNameAqua, NSAppearanceNameDarkAqua
  ]] isEqual:NSAppearanceNameDarkAqua];
  void *identity = NULL;
  memcpy(&identity,
         (const char *)(__bridge void *)item + ivar_getOffset(selectionField),
         sizeof(identity));
  void *word = NULL;
  if (wordField)
    memcpy(&word,
           (const char *)(__bridge void *)item + ivar_getOffset(wordField),
           sizeof(word));
  for (NSView *bg in item.subviews) {
    if ((__bridge void *)bg == word && [bg isKindOfClass:NSTextField.class])
      styleWord((NSTextField *)bg, compact && light);
    if ((__bridge void *)bg != identity || !bg.layer)
      continue;
    CALayer *mask = objc_getAssociatedObject(bg, &maskKey);
    BOOL trim = compact && fabs(NSHeight(bg.bounds) - 26) < 0.5;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (![bg.layer.cornerCurve isEqual:kCACornerCurveContinuous])
      bg.layer.cornerCurve = kCACornerCurveContinuous;
    if (trim && (!bg.layer.mask || bg.layer.mask == mask)) {
      if (!mask) {
        mask = [CALayer layer];
        mask.backgroundColor = NSColor.blackColor.CGColor;
        mask.cornerCurve = kCACornerCurveContinuous;
        mask.cornerRadius = 12;
        objc_setAssociatedObject(bg, &maskKey, mask,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
      }
      CGRect rect = CGRectInset(bg.layer.bounds, 0, 1);
      if (!CGRectEqualToRect(mask.frame, rect))
        mask.frame = rect;
      if (bg.layer.mask != mask)
        bg.layer.mask = mask;
    } else if (mask && bg.layer.mask == mask)
      bg.layer.mask = nil;
    [CATransaction commit];
  }
}
static void refreshItems(NSView *view) {
  if ([view isMemberOfClass:itemClass]) {
    roundSelection(view);
    return;
  }
  for (NSView *child in view.subviews)
    if (!child.hidden)
      refreshItems(child);
}
@interface WT697Host : NSView
@property(nonatomic, strong) NSGlassEffectView *glass;
@property(nonatomic, strong) NSView *candidate;
@end
@implementation WT697Host
- (void)resizeSubviewsWithOldSize:(NSSize)oldSize {
  [super resizeSubviewsWithOldSize:oldSize];
  [self arrange];
}
- (void)layout {
  [super layout];
  [self arrange];
  if (self.candidate)
    refreshItems(self.candidate);
}
- (void)arrange {
  BOOL compact = fabs(NSHeight(self.bounds) - 32) < 0.5;
  NSRect frame = compact ? NSInsetRect(self.bounds, 1, 2) : self.bounds;
  if (!NSEqualRects(self.glass.frame, frame))
    self.glass.frame = frame;
  CGFloat radius = compact ? 14 : 16;
  if (self.glass.cornerRadius != radius)
    self.glass.cornerRadius = radius;
  if (!NSEqualRects(self.candidate.frame, self.bounds))
    self.candidate.frame = self.bounds;
}
@end
static void layoutItem(NSView *item, SEL sel) {
  itemLayout(item, sel);
  roundSelection(item);
}
static void installItemLayout(Class cls, const char *field) {
  if (itemLayout || ![cls isSubclassOfClass:NSView.class])
    return;
  selectionField = class_getInstanceVariable(cls, field);
  if (!selectionField || ivar_getOffset(selectionField) < 0 ||
      ivar_getOffset(selectionField) + sizeof(void *) >
          class_getInstanceSize(cls))
    return;
  wordField =
      class_getInstanceVariable(cls, "$__lazy_storage_$_contentTextField");
  if (wordField &&
      (ivar_getOffset(wordField) < 0 ||
       ivar_getOffset(wordField) + sizeof(void *) > class_getInstanceSize(cls)))
    wordField = NULL;
  itemClass = cls;
  Method method = class_getInstanceMethod(cls, @selector(layout));
  itemLayout = (void (*)(NSView *, SEL))method_getImplementation(method);
  class_replaceMethod(cls, @selector(layout), (IMP)layoutItem,
                      method_getTypeEncoding(method));
}
static void refreshCandidateLayer(NSView *v, SEL s) {
  updateLayer(v, s);
  if (NSThread.isMainThread && objc_getAssociatedObject(v, &ownedWrapper)) {
    v.layer.backgroundColor = NULL;
  }
}
static void setGlassContent(NSWindow *w, SEL s, NSView *v) {
  if (!NSThread.isMainThread || ![w isMemberOfClass:panelClass]) {
    setContent(w, s, v);
    return;
  }
  if (@available(macOS 26.0, *)) {
    NSArray *prior = objc_getAssociatedObject(w, &previousStyle);
    if (prior && (v == prior[2] || v == prior[3]))
      return;
    if (objc_getAssociatedObject(w, &inTransition)) {
      setContent(w, s, v);
      return;
    }
    objc_setAssociatedObject(w, &inTransition, @YES,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try {
      if (prior) {
        NSView *previousCandidate = prior[2];
        WT697Host *previousWrapper = prior[3];
        objc_setAssociatedObject(previousCandidate, &ownedWrapper, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [previousCandidate removeFromSuperview];
        previousWrapper.candidate = nil;
        id fill = prior[4];
        previousCandidate.layer.backgroundColor =
            fill == NSNull.null ? NULL : (__bridge CGColorRef)fill;
        previousCandidate.needsDisplay = YES;
        w.backgroundColor = prior[0];
        w.opaque = [prior[1] boolValue];
        objc_setAssociatedObject(w, &previousStyle, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
      }
      if ([v isMemberOfClass:candidateClass]) {
        WT697Host *host = [[WT697Host alloc] initWithFrame:v.frame];
        NSGlassEffectView *glass =
            [[NSGlassEffectView alloc] initWithFrame:host.bounds];
        glass.style = NSGlassEffectViewStyleRegular;
        glass.cornerRadius = 16.0;
        CGColorRef c = v.layer.backgroundColor;
        objc_setAssociatedObject(w, &previousStyle,
                                 @[
                                   w.backgroundColor ?: NSColor.clearColor,
                                   @(w.isOpaque), v, host,
                                   c ? (__bridge id)c : NSNull.null
                                 ],
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, &ownedWrapper, @YES,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        w.opaque = NO;
        w.backgroundColor = NSColor.clearColor;
        host.glass = glass;
        host.candidate = v;
        [host addSubview:glass];
        [host addSubview:v];
        setContent(w, s, host);
        [host arrange];
        v.layer.backgroundColor = NULL;
        v.needsLayout = YES;
      } else {
        setContent(w, s, v);
      }
    } @finally {
      objc_setAssociatedObject(w, &inTransition, nil,
                               OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return;
  }
  setContent(w, s, v);
}
static void installHooks(Class panel, Class candidate) {
  if (!NSThread.isMainThread || setContent || !panel || !candidate)
    return;
  panelClass = panel;
  candidateClass = candidate;
  if (![panelClass isSubclassOfClass:NSPanel.class] ||
      ![candidateClass isSubclassOfClass:NSView.class])
    return;
  Method p = class_getInstanceMethod(panelClass, @selector(setContentView:));
  Method c = class_getInstanceMethod(candidateClass, @selector(updateLayer));
  if (!p || !c)
    return;
  setContent = (void (*)(NSWindow *, SEL, NSView *))method_getImplementation(p);
  updateLayer = (void (*)(NSView *, SEL))method_getImplementation(c);
  class_replaceMethod(candidateClass, @selector(updateLayer),
                      (IMP)refreshCandidateLayer, method_getTypeEncoding(c));
  class_replaceMethod(panelClass, @selector(setContentView:),
                      (IMP)setGlassContent, method_getTypeEncoding(p));
}
static void installCandidateDecoration(void) {
  if (@available(macOS 26.0, *)) {
    NSDictionary *info = NSBundle.mainBundle.infoDictionary;
    if (![info[@"CFBundleShortVersionString"] isEqual:@"3.0.3"] ||
        ![info[@"CFBundleIdentifier"]
            isEqual:@"com.tencent.inputmethod.wetype"] ||
        ![info[@"CFBundleVersion"] isEqual:@"697"])
      return;
    Class panel = objc_getClass("WeType.CandidatesPanel");
    if (!panel)
      panel = objc_getClass("_TtC6WeType15CandidatesPanel");
    Class candidate = objc_getClass("WeType.CandidateContentView");
    if (!candidate)
      candidate = objc_getClass("_TtC6WeType20CandidateContentView");
    installHooks(panel, candidate);
    Class item = objc_getClass("WeType.CandidateItemView");
    if (!item)
      item = objc_getClass("_TtC6WeType17CandidateItemView");
    installItemLayout(item, "$__lazy_storage_$_selectedBgView");
  }
}
__attribute__((constructor)) static void start(void) {
  dispatch_async(dispatch_get_main_queue(), ^{
    installCandidateDecoration();
  });
}

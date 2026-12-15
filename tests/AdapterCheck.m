#import "../src/CandidateGlass.m"
@interface CheckPanel : NSPanel
@end
@implementation CheckPanel
@end
@interface CheckCandidate : NSView
@end
@implementation CheckCandidate
- (void)updateLayer {
  self.layer.backgroundColor = NSColor.whiteColor.CGColor;
}
@end
@interface SpecialCandidate : CheckCandidate
@end
@implementation SpecialCandidate
@end
@interface CheckItem : NSView {
@public
  NSView *selection;
  NSTextField *word;
}
@end
@implementation CheckItem
@end
int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    installHooks(CheckPanel.class, CheckCandidate.class);
    installHooks(CheckPanel.class, CheckCandidate.class);
    CheckPanel *w = [[CheckPanel alloc]
        initWithContentRect:NSMakeRect(0, 0, 400, 48)
                  styleMask:NSWindowStyleMaskBorderless |
                            NSWindowStyleMaskNonactivatingPanel
                    backing:NSBackingStoreBuffered
                      defer:NO];
    w.opaque = YES;
    w.backgroundColor = NSColor.whiteColor;
    CheckCandidate *view =
        [[CheckCandidate alloc] initWithFrame:NSMakeRect(0, 0, 400, 48)];
    view.wantsLayer = YES;
    installItemLayout(CheckItem.class, "selection");
    CheckItem *item =
        [[CheckItem alloc] initWithFrame:NSMakeRect(0, 0, 60, 32)];
    item->selection = [[NSView alloc] initWithFrame:NSMakeRect(3, 3, 54, 26)];
    item->selection.wantsLayer = YES;
    [item addSubview:item->selection];
    [view addSubview:item];
    NSTextField *word = [NSTextField labelWithString:@"测试"];
    item->word = word;
    wordField = class_getInstanceVariable(CheckItem.class, "word");
    [item addSubview:word];
    NSView *other = [[NSView alloc] initWithFrame:view.frame];
    for (int i = 0; i < 3; i++) {
      w.appearance =
          [NSAppearance appearanceNamed:i % 2 ? NSAppearanceNameDarkAqua
                                              : NSAppearanceNameAqua];
      [view updateLayer];
      w.contentView = view;
      NSView *wrapper = w.contentView;
      w.contentView = view;
      NSCAssert(w.contentView == wrapper,
                @"Duplicate assignment replaced the wrapper");
      [w setContentSize:NSMakeSize(420, 32)];
      word.attributedStringValue = [[NSAttributedString alloc]
          initWithString:@"测试"
              attributes:@{
                NSForegroundColorAttributeName : [NSColor colorWithWhite:0
                                                                   alpha:0.72]
              }];
      item.needsLayout = YES;
      [wrapper layoutSubtreeIfNeeded];
      NSCAssert(((WT697Host *)wrapper).glass.cornerRadius == 14 &&
                    NSHeight(((WT697Host *)wrapper).glass.frame) == 28 &&
                    NSHeight(item->selection.layer.mask.frame) == 24,
                @"Concentric radii");
      NSColor *ink =
          [word.attributedStringValue attribute:NSForegroundColorAttributeName
                                        atIndex:0
                                 effectiveRange:NULL];
      if (i % 2 == 0)
        NSCAssert(fabs([ink colorUsingColorSpace:NSColorSpace.sRGBColorSpace]
                           .redComponent -
                       36 / 255.) < .01,
                  @"contrast");
      word.attributedStringValue = [[NSAttributedString alloc]
          initWithString:@"复用"
              attributes:@{
                NSForegroundColorAttributeName : [NSColor colorWithWhite:.26
                                                                   alpha:1]
              }];
      ink = [word.attributedStringValue attribute:NSForegroundColorAttributeName
                                          atIndex:0
                                   effectiveRange:NULL];
      if (i % 2 == 0)
        NSCAssert(fabs([ink colorUsingColorSpace:NSColorSpace.sRGBColorSpace]
                           .redComponent -
                       36 / 255.) < .01,
                  @"reused word");
      word.attributedStringValue = [[NSAttributedString alloc]
          initWithString:@"测试"
              attributes:@{
                NSForegroundColorAttributeName : NSColor.whiteColor
              }];
      refreshItems(view);
      NSCAssert([[word.attributedStringValue
                         attribute:NSForegroundColorAttributeName
                           atIndex:0
                    effectiveRange:NULL] isEqual:NSColor.whiteColor],
                @"selected text");
      [w setContentSize:NSMakeSize(420, 52)];
      [w.contentView layoutSubtreeIfNeeded];
      [view updateLayer];
      NSCAssert([((WT697Host *)wrapper).glass
                    isKindOfClass:NSGlassEffectView.class] &&
                    !item->selection.layer.mask,
                @"Expected native glass");
      NSCAssert(((WT697Host *)w.contentView).candidate == view,
                @"Original candidate view not retained");
      NSCAssert(view.layer.backgroundColor == nil && !w.isOpaque,
                @"Opaque background returned");
      NSCAssert(NSEqualSizes(view.frame.size, wrapper.bounds.size),
                @"candidate resizing failed");
      NSCAssert([wrapper hitTest:NSMakePoint(405, 25)] == view,
                @"candidate hit test failed");
      w.contentView = other;
      NSCAssert(w.contentView == other && w.isOpaque &&
                    CGColorEqualToColor(view.layer.backgroundColor,
                                        NSColor.whiteColor.CGColor),
                @"direct transition");
      SpecialCandidate *special =
          [[SpecialCandidate alloc] initWithFrame:view.frame];
      w.contentView = special;
      NSCAssert(w.contentView == special, @"subclass changed");
      w.contentView = view;
      w.contentView = nil;
      NSCAssert(w.contentView == nil && w.isOpaque,
                @"Wrapping survived nil assignment");
      w.contentView = other;
      NSCAssert(w.contentView == other && w.isOpaque &&
                    [w.backgroundColor isEqual:NSColor.whiteColor],
                @"Original non-candidate window styling not restored");
    }
    puts("PASS: candidate wrapping, original view retained, background "
         "suppressed, other mode restored (3 loops)");
  }
  return 0;
}

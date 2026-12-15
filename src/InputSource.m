#import <Carbon/Carbon.h>
#import <Foundation/Foundation.h>
int main(int argc, char **argv) {
  @autoreleasepool {
    NSArray *list = CFBridgingRelease(TISCreateInputSourceList(NULL, false));
    TISInputSourceRef current = TISCopyCurrentKeyboardInputSource();
    for (id item in list) {
      TISInputSourceRef s = (__bridge TISInputSourceRef)item;
      NSString *name = (__bridge NSString *)TISGetInputSourceProperty(
          s, kTISPropertyInputSourceID);
      if (!CFEqual(
              TISGetInputSourceProperty(s, kTISPropertyInputSourceCategory),
              kTISCategoryKeyboardInputSource))
        continue;
      if (argc > 1 && [name isEqualToString:@(argv[1])])
        return TISSelectInputSource(s) != 0;
      printf("%s %s\n", CFEqual(s, current) ? "*" : " ", name.UTF8String);
    }
    return argc > 1;
  }
}

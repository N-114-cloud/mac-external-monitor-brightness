#import <AppKit/AppKit.h>
#import "Live.h"
@interface BrightnessControls : NSViewController
- (void)refresh;
- (void)finish;
@property(nonatomic,readonly) BOOL writing;
@property(nonatomic,copy) void (^onFinish)(void);
@end

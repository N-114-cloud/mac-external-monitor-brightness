#import <AppKit/AppKit.h>
#import <sys/file.h>
#import <unistd.h>

@interface LightApp : NSObject <NSApplicationDelegate>
@end
@implementation LightApp {
    NSStatusItem *_item;
    NSTask *_panel;
    NSPipe *_close;
    BOOL _quitting;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    _item=[[NSStatusBar systemStatusBar]statusItemWithLength:NSSquareStatusItemLength];
    NSStatusBarButton *button=_item.button;
    button.image=[NSImage imageWithSystemSymbolName:@"sun.max.fill" accessibilityDescription:@"双屏亮度"];
    if(!button.image)button.title=@"亮度";
    [button setAccessibilityLabel:@"双屏亮度"];
    button.toolTip=@"双屏亮度 · 点击调节，右键退出";
    button.target=self;button.action=@selector(click:);
    [button sendActionOn:NSEventMaskLeftMouseUp|NSEventMaskRightMouseUp];
    if(![NSProcessInfo.processInfo.arguments containsObject:@"--login"]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,300*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self show];});
    }
}
- (void)click:(id)sender {
    if(NSApp.currentEvent.type==NSEventTypeRightMouseUp ||
       (NSApp.currentEvent.modifierFlags & NSEventModifierFlagControl)){
        NSMenu *menu=[[NSMenu alloc]initWithTitle:@"双屏亮度"];
        [menu addItemWithTitle:@"打开亮度面板" action:@selector(openPanel:) keyEquivalent:@""].target=self;
        [menu addItem:NSMenuItem.separatorItem];
        [menu addItemWithTitle:@"退出双屏亮度" action:@selector(quit:) keyEquivalent:@""].target=self;
        [_item setMenu:menu]; [_item.button performClick:nil]; _item.menu=nil;return;
    }
    if(_panel.isRunning){[self closePanel];return;}
    [self show];
}
- (void)openPanel:(id)sender {[self show];}
- (void)closePanel {
    [_close.fileHandleForWriting closeFile];_close=nil;
}
- (void)show {
    if(_panel.isRunning||_quitting)return;
    NSTask *panel=[NSTask new];
    NSURL *url=[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"Contents/Helpers/LightPanel.app/Contents/MacOS/LightPanel"];
    NSStatusBarButton *button=_item.button;
    NSRect anchor=[button.window convertRectToScreen:[button convertRect:button.bounds toView:nil]];
    if(!button.window.screen || !_item.visible || NSIsEmptyRect(anchor)){
        NSRect rect=NSScreen.mainScreen.visibleFrame;
        anchor=NSMakeRect(NSMaxX(rect)-180,NSMaxY(rect),1,1);
    }
    _close=[NSPipe pipe];panel.standardInput=_close;
    panel.executableURL=url;
    panel.arguments=@[@(NSMidX(anchor)).stringValue,@(NSMinY(anchor)).stringValue];
    panel.terminationHandler=^(NSTask *done){
        dispatch_async(dispatch_get_main_queue(),^{
            if(self->_panel==done){
                self->_panel=nil;self->_close=nil;
                if(self->_quitting)[NSApp terminate:nil];
            }
        });
    };
    NSError *err=nil;
    if([panel launchAndReturnError:&err])_panel=panel;
    else { _close=nil;[NSApp presentError:err]; }
}
- (void)quit:(id)sender {
    if(_panel.isRunning){_quitting=YES;[self closePanel];return;}
    [NSApp terminate:nil];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    [self show];return NO;
}
@end
int main(int argc,const char *argv[]){@autoreleasepool{
    NSString *file=[NSTemporaryDirectory() stringByAppendingPathComponent:@"local.n114cloud.DisplayBrightness.lock"];
    int lock=open(file.fileSystemRepresentation,O_CREAT|O_RDWR|O_CLOEXEC|O_NOFOLLOW,0600);
    if(lock<0 || flock(lock,LOCK_EX|LOCK_NB)) return 0;
    NSApplication *app=[NSApplication sharedApplication];
    [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
    LightApp *delegate=[LightApp new];app.delegate=delegate;
    [app run];(void)delegate;close(lock);return 0;
}}

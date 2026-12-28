#import "Controls.h"
#import <QuartzCore/QuartzCore.h>
@interface BrightWindow : NSPanel
@end
@implementation BrightWindow
- (BOOL)canBecomeKeyWindow {return YES;}
- (void)cancelOperation:(id)sender { [(BrightnessControls *)self.contentViewController finish]; }
@end
@interface PanelApp:NSObject <NSApplicationDelegate,NSWindowDelegate>
@end
@implementation PanelApp {
    BrightWindow *_win;
    BrightnessControls *_controls;
    NSFileHandle *_input;
    id _outside;
}
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSArray *args=NSProcessInfo.processInfo.arguments;
    if(args.count!=3){[NSApp terminate:nil];return;}
    CGFloat x=[args[1] doubleValue],y=[args[2] doubleValue];
    NSScreen *screen=NSScreen.mainScreen;
    for(NSScreen *s in NSScreen.screens) if(NSPointInRect(NSMakePoint(x,y-2),s.frame)){screen=s;break;}
    NSRect bounds=screen.visibleFrame;
    _controls=[BrightnessControls new];
    NSRect r=_controls.view.frame;
    r.origin.x=round(MAX(NSMinX(bounds)+8,MIN(x-r.size.width/2,NSMaxX(bounds)-r.size.width-8)));
    r.origin.y=round(MIN(y,NSMaxY(bounds))-r.size.height-7);
    _win=[[BrightWindow alloc]initWithContentRect:r styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    _win.title=@"双屏亮度";_win.opaque=NO;_win.hasShadow=YES;_win.backgroundColor=NSColor.clearColor;
    _win.hidesOnDeactivate=NO; _win.releasedWhenClosed=NO;
    _win.collectionBehavior=NSWindowCollectionBehaviorMoveToActiveSpace|NSWindowCollectionBehaviorFullScreenAuxiliary;
    _win.level=NSPopUpMenuWindowLevel;_win.delegate=self;
    NSVisualEffectView *back=[[NSVisualEffectView alloc]initWithFrame:_controls.view.bounds];
    back.material=NSVisualEffectMaterialPopover;back.blendingMode=NSVisualEffectBlendingModeBehindWindow;
    back.state=NSVisualEffectStateActive;back.wantsLayer=YES;
    back.layer.cornerRadius=18;back.layer.masksToBounds=YES;back.layer.cornerCurve=kCACornerCurveContinuous;
    back.layer.borderWidth=.6;back.layer.borderColor=[NSColor colorWithWhite:.58 alpha:.4].CGColor;
    NSView *contents=_controls.view;
    _controls.view=back;[back addSubview:contents];
    _win.contentViewController=_controls;
    [_win setFrame:r display:NO];
    _controls.onFinish=^{[NSApp terminate:nil];};
    _input=[NSFileHandle fileHandleWithStandardInput];
    __weak PanelApp *weak=self;
    _input.readabilityHandler=^(NSFileHandle *file){
        file.readabilityHandler=nil;
        dispatch_async(dispatch_get_main_queue(),^{PanelApp *s=weak;if(s)[s->_controls finish];});
    };
    // Like a transient popover. Observe only outside mouse-down events while visible.
    // A click on the status button is handled by the host, not by both processes.
    NSRect anchor=NSMakeRect(x-18,y-2,36,NSMaxY(screen.frame)-y+4);
    _outside=[NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown|NSEventMaskRightMouseDown|NSEventMaskOtherMouseDown handler:^(NSEvent *event){
        PanelApp *owner=weak;
        if(!owner || !owner->_win.visible)return;
        NSPoint pt=NSEvent.mouseLocation;
        if(!NSPointInRect(pt,owner->_win.frame) && !NSPointInRect(pt,anchor)) [owner->_controls finish];
    }];
    [_win orderFrontRegardless];
    [_controls refresh];
}
- (void)windowDidResignKey:(NSNotification *)note { if (_win.visible) [_controls finish]; }
- (void)applicationWillTerminate:(NSNotification *)note {
    if(_outside)[NSEvent removeMonitor:_outside];
    _input.readabilityHandler=nil;
}
@end
int main(int argc,const char *argv[]) {@autoreleasepool{
    NSApplication *app=NSApplication.sharedApplication;
    [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
    PanelApp *delegate=[PanelApp new];app.delegate=delegate;
    [app run];(void)delegate;return 0;
}}

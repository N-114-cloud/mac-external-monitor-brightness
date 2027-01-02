#import "Controls.h"
#import "Reading.h"
#import <unistd.h>
NSString *DBName(DBMonitor m){return m==Xiaomi?@"小米":@"CFORCE";}
static void spin(double s){[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]];}
static int counter[2],writes[2],levels[2]={34,27};
static DBState secondary=DBNoResponse;
DBState DBInspect(DBMonitor m,DBReading *r) {
    counter[m]++;
    if(m==CForce && secondary!=DBValid)return secondary;
    *r=(DBReading){{levels[m],100},400+m};return DBValid;
}
BOOL DBGet(DBMonitor m,DBReading *r){return DBInspect(m,r)==DBValid;}
BOOL DBPreview(DBMonitor m,uint64_t port,int target){
    if(port!=400+m)abort();
    levels[m]=target;writes[m]++;return YES;
}
static BOOL has(NSView *v,NSString *s){
    for(NSView *e in v.subviews)if([e isKindOfClass:NSTextField.class]&&[[(NSTextField *)e stringValue] containsString:s])return YES;
    return NO;
}
static void checkPreset(NSButton *button,NSSlider *slider,int target){
    NSInteger i=slider.tag;
    int other=levels[1-i],otherWrites=writes[1-i],before=writes[i];
    assert(button.enabled && button.tag==i);
    NSString *expected=[NSString stringWithFormat:@"%d%%",target];
    assert([button.title isEqual:expected]);
    assert([button.accessibilityLabel containsString:DBName(i)]);
    [button sendAction:button.action to:button.target];
    assert(slider.intValue==target);
    spin(.35);
    assert(levels[i]==target && writes[i]==before+1 && DBPrevious(i).intValue==target);
    assert(levels[1-i]==other && writes[1-i]==otherWrites);
    assert(slider.intValue==target && button.enabled);
    printf("PASS preset screen=%ld brightness=%d other=%d unchanged\n",(long)i,target,other);
}
int main(void){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    BrightnessControls *c=[BrightnessControls new];
    NSView *v=c.view;
    NSSlider *a=nil,*b=nil;
    for(NSView *e in v.subviews)if([e isKindOfClass:NSSlider.class]){
        if(e.tag==0)a=(NSSlider *)e;else b=(NSSlider *)e;
    }
    assert(a&&b);
    NSButton *low[2]={nil,nil},*high[2]={nil,nil};
    for(NSView *e in v.subviews)if([e isKindOfClass:NSButton.class]){
        NSButton *p=(NSButton *)e;
        if(![p.title hasSuffix:@"%"])continue;
        assert(NSContainsRect(v.bounds,p.frame));
        for(NSView *other in v.subviews)if(other!=p)assert(!NSIntersectsRect(other.frame,p.frame));
        NSInteger i=p.tag;
        assert((i==0 || i==1) && !p.enabled);
        if([p.title isEqual:@"10%"]){assert(!low[i]);low[i]=p;}
        else {assert(!high[i]);high[i]=p;}
    }
    for(int i=0;i<2;i++){
        assert(low[i] && high[i] && NSMaxX(low[i].frame)<NSMinX(high[i].frame));
        assert(NSMaxY(high[i].frame)<NSMinY((i==0?a:b).frame));
    }
    assert(NSMinY(low[0].frame)>NSMaxY(b.frame));
    DBRemember(CForce,(DBReading){{27,100},401});
    [c refresh];spin(.2);assert(a.enabled && !b.enabled && a.intValue==34);
    assert(low[0].enabled && high[0].enabled && !low[1].enabled && !high[1].enabled);
    [high[1] sendAction:high[1].action to:high[1].target];
    a.intValue=37;[a sendAction:a.action to:a.target];spin(1.55);
    assert(writes[0]==1 && writes[1]==0 && a.intValue==37 && !b.enabled);
    assert(has(v,@"未确认") && has(v,@"27%") && counter[1]==3);
    secondary=DBValid;[c refresh];spin(.3);assert(a.enabled && b.enabled && b.intValue==27);
    checkPreset(low[0],a,10);
    checkPreset(high[0],a,95);
    checkPreset(low[1],b,10);
    checkPreset(high[1],b,100);
    for(int i=0;i<2;i++)[low[i] sendAction:low[i].action to:low[i].target];
    for(int i=0;i<2;i++)[high[i] sendAction:high[i].action to:high[i].target];
    spin(.55);
    assert(!c.writing && a.intValue==95 && b.intValue==100 && levels[0]==95 && levels[1]==100);
    assert(DBPrevious(Xiaomi).intValue==95 && DBPrevious(CForce).intValue==100);
    secondary=DBAbsent;
    [NSNotificationCenter.defaultCenter postNotificationName:NSApplicationDidChangeScreenParametersNotification object:nil];
    for(int i=0;i<2;i++)assert(!low[i].enabled && !high[i].enabled);
    assert(!a.enabled&&!b.enabled);spin(.95);assert(a.enabled && !b.enabled && has(v,@"未连接"));
    assert(low[0].enabled && high[0].enabled && !low[1].enabled && !high[1].enabled);
    [low[1] sendAction:low[1].action to:low[1].target];
    assert(!c.writing && b.intValue==100);
    [c finish];
    puts("PASS panel: independent sliders, real-time readback, disabled cache, reconnect, disconnect");
    return 0;
}}

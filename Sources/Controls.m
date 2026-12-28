#import "Controls.h"

static NSTextField *text(NSString *s,NSRect frame,NSFont *font) {
    NSTextField *v=[NSTextField labelWithString:s];
    v.font=font;v.frame=frame;v.lineBreakMode=NSLineBreakByTruncatingTail;
    return v;
}
static NSButton *icon(NSString *name,NSString *help,NSRect frame,id target,SEL action) {
    NSImage *image=[NSImage imageWithSystemSymbolName:name accessibilityDescription:help];
    NSButton *b=[NSButton buttonWithImage:image target:target action:action];
    b.frame=frame;b.bordered=NO;b.toolTip=help;b.contentTintColor=NSColor.secondaryLabelColor;
    [b setAccessibilityLabel:help];
    [b setButtonType:NSButtonTypeMomentaryChange];return b;
}
@implementation BrightnessControls {
    DBLive *_live[2];
    NSSlider *_bar[2];
    NSButton *_less[2],*_more[2],*_reload;
    NSTextField *_val[2],*_message;
    BOOL _loading,_closing,_readable[2];
    dispatch_queue_t _io;
}
- (instancetype)init {
    if((self=[super initWithNibName:nil bundle:nil])){
        _io=dispatch_queue_create("local.n114cloud.brightness.read",DISPATCH_QUEUE_SERIAL);
        for(int s=0;s<2;s++)_live[s]=[[DBLive alloc]initWithScreen:s];
    }
    return self;
}
- (void)loadView {
    NSView *v=[[NSView alloc]initWithFrame:NSMakeRect(0,0,336,240)];
    self.view=v;
    [v addSubview:text(@"双屏亮度",NSMakeRect(20,198,220,24),[NSFont systemFontOfSize:17 weight:NSFontWeightSemibold])];
    _reload=icon(@"arrow.clockwise",@"重新读取两块屏幕的亮度",NSMakeRect(258,198,26,26),self,@selector(reload:));
    [v addSubview:_reload];
    [v addSubview:icon(@"xmark.circle.fill",@"关闭面板",NSMakeRect(294,198,26,26),self,@selector(closePanel:))];
    for(NSInteger i=0;i<2;i++){
        CGFloat y=162-73*i;
        NSString *name=i==0?@"小米主屏":@"CFORCE 副屏";
        NSImageView *screen=[[NSImageView alloc]initWithFrame:NSMakeRect(20,y+1,20,19)];
        screen.image=[NSImage imageWithSystemSymbolName:i==0?@"display":@"rectangle.portrait" accessibilityDescription:nil];
        screen.imageScaling=NSImageScaleProportionallyUpOrDown;
        screen.contentTintColor=NSColor.secondaryLabelColor;[v addSubview:screen];
        [v addSubview:text(name,NSMakeRect(47,y,168,21),[NSFont systemFontOfSize:14 weight:NSFontWeightMedium])];
        _val[i]=text(@"—",NSMakeRect(205,y,111,22),[NSFont monospacedDigitSystemFontOfSize:15 weight:NSFontWeightSemibold]);
        _val[i].alignment=NSTextAlignmentRight; [v addSubview:_val[i]];
        _less[i]=icon(@"minus.circle",[name stringByAppendingString:@"降低 1%"],NSMakeRect(14,y-34,30,28),self,@selector(step:));
        _more[i]=icon(@"plus.circle",[name stringByAppendingString:@"提高 1%"],NSMakeRect(292,y-34,30,28),self,@selector(step:));
        _less[i].tag=i; _more[i].tag=i;
        [v addSubview:_less[i]];[v addSubview:_more[i]];
        _bar[i]=[NSSlider sliderWithValue:0 minValue:0 maxValue:100 target:self action:@selector(move:)];
        _bar[i].frame=NSMakeRect(47,y-33,242,26);_bar[i].tag=i;_bar[i].continuous=YES;
        [_bar[i] setAccessibilityLabel:[name stringByAppendingString:@"硬件亮度"]];
        _bar[i].toolTip=@"拖动实时调节，或点两侧按钮微调";
        _bar[i].altIncrementValue=5;
        [v addSubview:_bar[i]];
        _bar[i].enabled=_less[i].enabled=_more[i].enabled=NO;
    }
    NSBox *line=[[NSBox alloc]initWithFrame:NSMakeRect(20,42,296,1)];line.boxType=NSBoxSeparator;[v addSubview:line];
    _message=text(@"正在读取…",NSMakeRect(20,12,300,18),[NSFont systemFontOfSize:12]);
    _message.textColor=NSColor.secondaryLabelColor;[v addSubview:_message];
}
- (BOOL)writing {return _live[0].writing || _live[1].writing;}
- (void)info:(NSString *)s {
    _message.stringValue=s;
    _reload.enabled=!_loading&&!self.writing;
}
- (void)showValue:(int)val index:(NSInteger)i {
    _val[i].stringValue=[NSString stringWithFormat:@"%d%%",val];
    _more[i].enabled=_readable[i] && val<100;
    _less[i].enabled=_readable[i] && val>0;
}
- (void)update:(NSInteger)i reading:(DBReading)r ok:(BOOL)ok {
    _bar[i].enabled=_readable[i]=ok;
    [_live[i] bind:ok?r:(DBReading){0}];
    if(ok){
        _bar[i].integerValue=r.level.value;
        [self showValue:r.level.value index:i];
    }else{
        _less[i].enabled=_more[i].enabled=NO;
        _val[i].stringValue=@"未连接";
    }
}
- (void)reload:(id)sender {[self refresh];}
- (void)refresh {
    if(_loading || self.writing || _closing)return;
    (void)self.view;_loading=YES;
    for(int i=0;i<2;i++)_bar[i].enabled=_less[i].enabled=_more[i].enabled=NO;
    [self info:@"正在读取显示器亮度…"];
    dispatch_async(_io,^{ @autoreleasepool {
        DBReading a={0},b={0};
        BOOL first=DBGet(Xiaomi,&a),second=DBGet(CForce,&b);
        dispatch_async(dispatch_get_main_queue(),^{
            if(self->_closing)return;
            self->_loading=NO;
            [self update:0 reading:a ok:first];[self update:1 reading:b ok:second];
            [self info:first&&second?@"拖动实时预览，点 − 或 + 微调 1%":@"请检查显示器连接和 DDC/CI 开关，再刷新"];
        });
    }});
}
- (void)step:(NSButton *)sender {
    NSInteger i=sender.tag; NSSlider *s=_bar[i];
    s.intValue=MAX(0,MIN(100,s.intValue+(sender==_more[i]?1:-1)));
    [self move:s];
}
- (void)move:(NSSlider *)sender {
    NSInteger i=sender.tag;
    if(_closing||i<0||i>1||_loading||!_readable[i]||_bar[i]!=sender)return;
    int target=(int)lround(sender.doubleValue);
    [self showValue:target index:i];
    __weak BrightnessControls *weakSelf=self;
    [_live[i] moveTo:target completion:^(DBReading r,BOOL read,BOOL matched){
        BrightnessControls *owner=weakSelf;if(!owner)return;
        [owner update:i reading:r ok:read];
        if(owner->_closing){[owner finish];return;}
        if(!owner.writing){
            if(!read){[owner info:@"读取失败，请检查显示器连接后刷新"];}
            else if(!matched){[owner info:@"已按显示器实际亮度更新，请重试"];}
            else [owner info:[NSString stringWithFormat:@"%@亮度已确认  %d%%",DBName(i),r.level.value]];
        }
    }];
    [self info:[NSString stringWithFormat:@"正在调节%@亮度…",DBName(i)]];
}
- (void)closePanel:(id)sender {[self finish];}
- (void)finish {
    if(!_closing){_closing=YES;[self.view.window orderOut:nil];}
    if(!self.writing && _onFinish)_onFinish();
}
@end

#import "Controls.h"
#import "Reading.h"

static const int presetLevels[2][2]={[Xiaomi]={10,95},[CForce]={10,100}};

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
    NSButton *_preset[2][2];
    NSTextField *_val[2],*_message;
    BOOL _loading,_closing,_changed,_readable[2];
    NSInteger _pending;
}
- (instancetype)init {
    if((self=[super initWithNibName:nil bundle:nil])){
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(layoutChanged:)
            name:NSApplicationDidChangeScreenParametersNotification object:nil];
        for(int s=0;s<2;s++)_live[s]=[[DBLive alloc]initWithScreen:s];
    }
    return self;
}
- (void)loadView {
    NSView *v=[[NSView alloc]initWithFrame:NSMakeRect(0,0,400,326)];
    self.view=v;
    [v addSubview:text(@"双屏亮度",NSMakeRect(20,282,220,24),[NSFont systemFontOfSize:17 weight:NSFontWeightSemibold])];
    _reload=icon(@"arrow.clockwise",@"重新读取两块屏幕的亮度",NSMakeRect(322,282,26,26),self,@selector(reload:));
    [v addSubview:_reload];
    [v addSubview:icon(@"xmark.circle.fill",@"关闭面板",NSMakeRect(358,282,26,26),self,@selector(closePanel:))];
    for(NSInteger i=0;i<2;i++){
        CGFloat y=240-111*i;
        NSString *name=i==0?@"小米主屏":@"CFORCE 副屏";
        NSImageView *screen=[[NSImageView alloc]initWithFrame:NSMakeRect(20,y+1,20,19)];
        screen.image=[NSImage imageWithSystemSymbolName:i==0?@"display":@"rectangle.portrait" accessibilityDescription:nil];
        screen.imageScaling=NSImageScaleProportionallyUpOrDown;
        screen.contentTintColor=NSColor.secondaryLabelColor;[v addSubview:screen];
        [v addSubview:text(name,NSMakeRect(47,y,115,21),[NSFont systemFontOfSize:14 weight:NSFontWeightMedium])];
        _val[i]=text(@"—",NSMakeRect(162,y,218,22),[NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightMedium]);
        _val[i].alignment=NSTextAlignmentRight; [v addSubview:_val[i]];
        _less[i]=icon(@"minus.circle",[name stringByAppendingString:@"降低 1%"],NSMakeRect(14,y-34,30,28),self,@selector(step:));
        _more[i]=icon(@"plus.circle",[name stringByAppendingString:@"提高 1%"],NSMakeRect(356,y-34,30,28),self,@selector(step:));
        _less[i].tag=i; _more[i].tag=i;
        [v addSubview:_less[i]];[v addSubview:_more[i]];
        _bar[i]=[NSSlider sliderWithValue:0 minValue:0 maxValue:100 target:self action:@selector(move:)];
        _bar[i].frame=NSMakeRect(47,y-33,306,26);_bar[i].tag=i;_bar[i].continuous=YES;
        [_bar[i] setAccessibilityLabel:[name stringByAppendingString:@"硬件亮度"]];
        _bar[i].toolTip=@"拖动实时调节，或点两侧按钮微调";
        _bar[i].altIncrementValue=5;
        [v addSubview:_bar[i]];
        NSTextField *label=text(@"快捷亮度",NSMakeRect(20,y-63,72,19),[NSFont systemFontOfSize:12]);
        label.textColor=NSColor.secondaryLabelColor;
        [v addSubview:label];
        for(NSInteger k=0;k<2;k++){
            NSString *level=[NSString stringWithFormat:@"%d%%",presetLevels[i][k]];
            NSButton *b=[NSButton buttonWithTitle:level target:self action:@selector(applyPreset:)];
            b.frame=NSMakeRect(92+148*k,y-68,144,30);
            b.tag=i;
            b.font=[NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightMedium];
            b.image=[NSImage imageWithSystemSymbolName:k==0?@"sun.min":@"sun.max.fill" accessibilityDescription:nil];
            b.imagePosition=NSImageLeading;
            b.toolTip=[NSString stringWithFormat:@"将 %@ 亮度设为 %@",name,level];
            [b setAccessibilityLabel:b.toolTip];
            _preset[i][k]=b;
            [v addSubview:b];
        }
        [self syncControls:i];
    }
    NSBox *line=[[NSBox alloc]initWithFrame:NSMakeRect(20,42,360,1)];line.boxType=NSBoxSeparator;[v addSubview:line];
    _message=text(@"正在读取…",NSMakeRect(20,12,360,18),[NSFont systemFontOfSize:12]);
    _message.textColor=NSColor.secondaryLabelColor;[v addSubview:_message];
}
- (BOOL)writing {return _live[0].writing || _live[1].writing;}
- (void)info:(NSString *)s {
    _message.stringValue=s;_message.toolTip=s;
    _reload.enabled=!_loading && !self.writing && !_closing && !_changed;
}
- (void)syncControls:(NSInteger)i {
    BOOL ready=_readable[i] && !_changed && !_closing;
    _bar[i].enabled=ready;
    _more[i].enabled=ready && _bar[i].intValue<100;
    _less[i].enabled=ready && _bar[i].intValue>0;
    for(int k=0;k<2;k++){
        NSButton *b=_preset[i][k];
        b.enabled=ready;
        BOOL selected=ready && _bar[i].intValue==presetLevels[i][k];
        b.bezelColor=selected?NSColor.controlAccentColor:nil;
    }
}
- (void)showValue:(int)val index:(NSInteger)i {
    _val[i].textColor=NSColor.labelColor;
    _val[i].toolTip=nil;
    _val[i].stringValue=[NSString stringWithFormat:@"%d%%",val];
    [self syncControls:i];
}
- (void)update:(NSInteger)i reading:(DBReading)r state:(DBState)state {
    BOOL ok=state==DBValid;
    _readable[i]=ok;
    [_live[i] bind:ok?r:(DBReading){0}];
    if(ok){
        _bar[i].hidden=_less[i].hidden=_more[i].hidden=NO;
        _bar[i].integerValue=r.level.value;
        [self showValue:r.level.value index:i];
    }else{
        [self syncControls:i];
        NSString *why=state==DBAbsent?@"未连接":state==DBNoResponse?@"亮度无应答":
            state==DBInvalidRange?@"范围不支持":@"接口未确认";
        NSNumber *last=DBPrevious(i);
        _val[i].textColor=NSColor.secondaryLabelColor;
        _val[i].stringValue=last?[NSString stringWithFormat:@"%@ · 上次 %@%%（未确认）",why,last]:why;
        _val[i].toolTip=_val[i].stringValue;
        _bar[i].integerValue=last?last.integerValue:50;
        _bar[i].hidden=_less[i].hidden=_more[i].hidden=!last;
    }
}
- (void)reload:(id)sender {[self refresh];}
- (void)layoutChanged:(NSNotification *)notification {
    if(_closing)return;
    _changed=YES;
    _reload.enabled=NO;
    for(int i=0;i<2;i++){_readable[i]=NO;[self syncControls:i];}
    [self performSelector:@selector(recheck) withObject:nil afterDelay:.55];
}
- (void)recheck {
    if(_changed && !_closing && !_loading && !self.writing)[self refresh];
}
- (void)refresh {
    if(_loading || self.writing || _closing)return;
    (void)self.view;_loading=YES;_pending=2;_changed=NO;
    [self info:@"正在读取两块屏幕的硬件亮度…"];
    for(int i=0;i<2;i++){
        _readable[i]=NO;
        [self syncControls:i];
        _bar[i].hidden=_less[i].hidden=_more[i].hidden=YES;
        _val[i].stringValue=@"读取中…";
        DBRefresh(i,^BOOL{return self->_closing;},^(DBReading r,DBState state,NSInteger tries){
            if(!self->_changed){
                if(state==DBValid)DBRemember(i,r);
                [self update:i reading:r state:state];
            }
            self->_loading=--self->_pending!=0;
            if(!self->_loading && !self.writing) {
                [self info:self->_readable[0]&&self->_readable[1]?@"拖动实时预览，点 − 或 + 微调 1%":@"请检查未响应屏幕的供电、连接和 DDC/CI，再点刷新"];
                [self recheck];
            }
        });
    }
}
- (void)applyPreset:(NSButton *)sender {
    NSInteger i=sender.tag;
    if(i<0 || i>1 || !sender.enabled || _closing || _changed || !_readable[i])return;
    for(int k=0;k<2;k++){
        if(sender!=_preset[i][k])continue;
        _bar[i].intValue=presetLevels[i][k];
        [self move:_bar[i]];
        return;
    }
}
- (void)step:(NSButton *)sender {
    NSInteger i=sender.tag;
    if(i<0||i>1||_closing||_changed||!_readable[i])return;
    if(sender!=_more[i] && sender!=_less[i])return;
    NSSlider *s=_bar[i];
    s.intValue=MAX(0,MIN(100,s.intValue+(sender==_more[i]?1:-1)));
    [self move:s];
}
- (void)move:(NSSlider *)sender {
    NSInteger i=sender.tag;
    if(_closing||i<0||i>1||_changed||!_readable[i]||_bar[i]!=sender)return;
    int target=(int)lround(sender.doubleValue);
    [self showValue:target index:i];
    __weak BrightnessControls *weakSelf=self;
    [_live[i] moveTo:target completion:^(DBReading r,BOOL read,BOOL matched){
        BrightnessControls *owner=weakSelf;if(!owner)return;
        if(read && !owner->_changed)DBRemember(i,r);
        if(!owner->_changed)[owner update:i reading:r state:read?DBValid:DBNoResponse];
        if(owner->_closing){[owner finish];return;}
        if(owner->_changed){[owner recheck];return;}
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

#import "Reading.h"

static NSString *key(DBMonitor m){
    return m==Xiaomi?@"last.61a9-300c":@"last.3092-d014";
}
void DBRemember(DBMonitor m,DBReading r){
    if(r.portID && r.level.maximum==100 && r.level.value>=0 && r.level.value<=100)
        [NSUserDefaults.standardUserDefaults setInteger:r.level.value forKey:key(m)];
}
NSNumber *DBPrevious(DBMonitor m){
    id v=[NSUserDefaults.standardUserDefaults objectForKey:key(m)];
    return [v isKindOfClass:NSNumber.class] && [v integerValue]>=0 && [v integerValue]<=100 ? v:nil;
}
// Each invocation resolves the hardware port again. A failed display does not hold the other.
static void attempt(DBMonitor m,NSInteger index,BOOL (^cancelled)(void),DBResult result){
    if(cancelled())return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        @autoreleasepool{
            DBReading reading={0};
            DBState state=DBInspect(m,&reading);
            dispatch_async(dispatch_get_main_queue(),^{
                if(cancelled())return;
                if(index<2 && (state==DBNoResponse || state==DBUnavailable)){
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(index==0?350:950)*NSEC_PER_MSEC),
                        dispatch_get_main_queue(),^{attempt(m,index+1,cancelled,result);});
                } else {
                    result(reading,state,index+1);
                }
            });
        }
    });
}
void DBRefresh(DBMonitor m,BOOL (^cancelled)(void),DBResult result){
    NSCAssert(NSThread.isMainThread,@"refresh on main thread");
    attempt(m,0,cancelled,result);
}

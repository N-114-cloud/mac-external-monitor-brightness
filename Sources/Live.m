#import "Live.h"
#import <unistd.h>

// The UI publishes a single desired value. A drag never builds a FIFO of past values.
@implementation DBLive {
    DBMonitor _monitor;
    DBReading _source;
    int _wanted;
    uint64_t _version;
    BOOL _writing;
    dispatch_queue_t _worker;
    void (^_callback)(DBReading,BOOL,BOOL);
}
- (instancetype)initWithScreen:(DBMonitor)m {
    if((self=[super init])) {
        _monitor=m;
        _worker=dispatch_queue_create("local.n114cloud.brightness.drag", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL);
    }
    return self;
}
- (BOOL)writing { return _writing; }
- (void)bind:(DBReading)r {
    NSAssert(!_writing,@"busy while binding");
    _source=r; _wanted=r.level.value;
}
- (void)moveTo:(int)value completion:(void (^)(DBReading,BOOL,BOOL))block {
    NSAssert(NSThread.isMainThread,@"main");
    if(value<0 || value>100 || !_source.portID || _source.level.maximum!=100) return;
    @synchronized(self) {
        if(_writing && _wanted==value) return;
        _wanted=value; _version++;
    }
    _callback=[block copy];
    if(!_writing){ _writing=YES; [self pump]; }
}
- (void)pump {
    DBReading bound=_source;
    dispatch_async(_worker,^{
        uint64_t seen=0;
        int sent=-1,target=0;
        BOOL ok=YES,read=NO,matched=NO;
        DBReading result={0};
        while(YES) {
            @synchronized(self){ seen=self->_version; target=self->_wanted; }
            if(sent!=target){
                @autoreleasepool { ok=DBPreview(self->_monitor,bound.portID,target); }
                sent=target;
                usleep(75000);
            }
            if(ok){
                @synchronized(self){ if(seen!=self->_version)continue; }
                usleep(35000);
                @synchronized(self){ if(seen!=self->_version)continue; }
            }
            for(int i=0;i<3;i++){
                @autoreleasepool { read=DBGet(self->_monitor,&result); }
                matched=read && bound.portID==result.portID && result.level.value==sent;
                if(matched || !ok || (read && bound.portID!=result.portID))break;
                @synchronized(self){ if(seen!=self->_version)break; }
                if(i<2)usleep(70000);
            }
            break;
        }
        dispatch_async(dispatch_get_main_queue(),^{
            if(seen!=self->_version && ok && read && result.portID==bound.portID){
                [self pump];return;
            }
            self->_writing=NO;
            self->_source=read?result:(DBReading){0};
            void (^cb)(DBReading,BOOL,BOOL)=self->_callback;
            self->_callback=nil;
            if(cb)cb(result,read,matched && seen==self->_version);
        });
    });
}
@end

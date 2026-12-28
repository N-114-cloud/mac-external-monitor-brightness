#import "DDC.h"
@interface DBLive:NSObject
- (instancetype)initWithScreen:(DBMonitor)monitor;
- (void)bind:(DBReading)reading;
- (void)moveTo:(int)value completion:(void (^)(DBReading result, BOOL readOK, BOOL matched))block;
@property (readonly) BOOL writing;
@end

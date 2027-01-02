#import <Foundation/Foundation.h>
typedef NS_ENUM(NSInteger, DBMonitor) { Xiaomi=0, CForce=1 };
typedef struct { int value; int maximum; } DBLevel;
FOUNDATION_EXPORT NSString *DBName(DBMonitor m);
FOUNDATION_EXPORT BOOL DBRead(DBMonitor m, DBLevel *out);
FOUNDATION_EXPORT BOOL DBReadContrast(DBMonitor m, DBLevel *out);
// Change only MCCS luminance. Refuse to write on a different range or changed hardware.
FOUNDATION_EXPORT BOOL DBSet(DBMonitor m, DBLevel before, int target, DBLevel *out);
// A drag is bound to one validated hardware connection, never to a display index.
typedef struct { DBLevel level; uint64_t portID; } DBReading;
FOUNDATION_EXPORT BOOL DBGet(DBMonitor m, DBReading *reading);
FOUNDATION_EXPORT BOOL DBPreview(DBMonitor m, uint64_t portID, int target);
typedef NS_ENUM(NSInteger, DBState) { DBValid, DBAbsent, DBUnavailable, DBNoResponse, DBInvalidRange };
FOUNDATION_EXPORT DBState DBInspect(DBMonitor m, DBReading *reading);

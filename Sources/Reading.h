#import "DDC.h"
typedef void (^DBResult)(DBReading,DBState,NSInteger);
FOUNDATION_EXPORT void DBRefresh(DBMonitor m,BOOL (^cancelled)(void),DBResult result);
FOUNDATION_EXPORT void DBRemember(DBMonitor m,DBReading r);
FOUNDATION_EXPORT NSNumber *DBPrevious(DBMonitor m);

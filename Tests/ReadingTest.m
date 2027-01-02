#import "Reading.h"
#import <unistd.h>
static int calls[2]={0,0};
static DBState miss=DBNoResponse;
DBState DBInspect(DBMonitor m,DBReading *out) {
    int n=++calls[m];
    if(m==CForce && n!=3){usleep(20000);return miss;}
    *out=(DBReading){{m==Xiaomi?0:46,100},1003+m};
    return DBValid;
}
static void spin(double s) {
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]];
}
int main(void){@autoreleasepool{
    __block int count=0;
    double t=NSProcessInfo.processInfo.systemUptime;
    for(int i=0;i<2;i++)DBRefresh(i,^BOOL{return NO;},^(DBReading r,DBState state,NSInteger n){
        if(state==DBValid)DBRemember(i,r);
        printf("screen=%d state=%ld valid=%d brightness=%d attempts=%ld latency=%.3fs\n",i,
            (long)state,state==DBValid,state==DBValid?r.level.value:-1,(long)n,NSProcessInfo.processInfo.systemUptime-t);
        assert((count==0 && i==0 && n==1) || (count==1 && i==1 && n==3));
        assert(state==DBValid && r.portID && DBPrevious(i)!=nil && DBPrevious(i).intValue==r.level.value);
        count++;
    });
    while(count<2 && NSProcessInfo.processInfo.systemUptime-t<10)spin(.05);
    assert(count==2);
    DBRefresh(CForce,^BOOL{return NO;},^(DBReading r,DBState state,NSInteger n){
        assert(!r.portID && n==3 && state==DBNoResponse && DBPrevious(CForce).intValue==46);count++;
    });
    spin(1.85);assert(count==3);
    miss=DBAbsent;
    DBRefresh(CForce,^BOOL{return NO;},^(DBReading r,DBState state,NSInteger n){
        assert(!r.portID && n==1 && state==DBAbsent);count++;
    });
    spin(.25);assert(count==4);
    __block BOOL closing=NO;
    DBRefresh(CForce,^BOOL{return closing;},^(DBReading r,DBState state,NSInteger n){abort();});
    closing=YES;spin(.25);
    assert(calls[0]==1 && calls[1]==8);
    puts("PASS independent reads, transient error, cached actual 0, failed retry bound, disconnect, cancellation");
    return 0;
}}

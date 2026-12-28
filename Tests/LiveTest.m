#import "Live.h"
#import <unistd.h>
static int values[2]={93,100};
static int writes[2]={0,0};
static BOOL drop=NO;
static int returns=0;
BOOL DBGet(DBMonitor m, DBReading *out) {
    if(drop)return NO; usleep(50000);
    *out=(DBReading){{values[m],100},1001+m};
    return YES;
}
BOOL DBPreview(DBMonitor m,uint64_t id,int target) {
    if(drop||id!=1001+m)return NO;
    values[m]=target;writes[m]++;return YES;
}
static void spin(double seconds){
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}
int main(void){ @autoreleasepool{
    DBLive *a=[[DBLive alloc]initWithScreen:Xiaomi],*b=[[DBLive alloc]initWithScreen:CForce];
    DBReading r;
    DBGet(Xiaomi,&r);[a bind:r]; DBGet(CForce,&r);[b bind:r];
    void (^check)(DBReading,BOOL,BOOL)=^(DBReading level,BOOL ok,BOOL matches){
        assert(ok&&matches);returns++;
    };
    [a moveTo:-1 completion:check];[b moveTo:101 completion:check];
    assert(!a.writing&&!b.writing);
    for(int t=0;t<101;t++){
        [a moveTo:t completion:check];
        [b moveTo:100-t completion:check];
        usleep(4000);
    }
    assert(writes[0]>=2 && writes[1]>=2 && returns==0);
    spin(.55);
    assert(values[0]==100 && values[1]==0 && returns==2 && !a.writing && !b.writing);
    assert(writes[0]<15 && writes[1]<15);
    printf("202 inputs coalesced into %d / %d writes, last targets %d / %d\n",writes[0],writes[1],values[0],values[1]);
    [a moveTo:48 completion:check]; spin(.12);[a moveTo:66 completion:check];spin(.5);
    assert(values[0]==66 && !a.writing && returns==3);
    drop=YES;
    [a moveTo:60 completion:^(DBReading level, BOOL ok,BOOL matches){assert(!ok&&!matches);returns++;}];
    spin(.4);
    assert(!a.writing && returns==4 && values[0]==66);
    [a moveTo:3 completion:check];assert(!a.writing);
    puts("PASS: bounds, concurrent inputs, no queued trailing values, disconnect, final confirmation");
    return 0;
}}

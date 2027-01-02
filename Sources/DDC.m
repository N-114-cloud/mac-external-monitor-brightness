#import "DDC.h"
#import <IOKit/IOKitLib.h>
#import <dlfcn.h>
#import <unistd.h>
typedef CFTypeRef (*CreateFn)(CFAllocatorRef,io_service_t);
typedef IOReturn (*I2CFn)(CFTypeRef,uint32_t,uint32_t,void*,uint32_t);
static CreateFn createAV;
static I2CFn readI2C,writeI2C;
static BOOL ready(void){
    static dispatch_once_t once;
    dispatch_once(&once,^{
        createAV=(CreateFn)dlsym(RTLD_DEFAULT,"IOAVServiceCreateWithService");
        readI2C=(I2CFn)dlsym(RTLD_DEFAULT,"IOAVServiceReadI2C");
        writeI2C=(I2CFn)dlsym(RTLD_DEFAULT,"IOAVServiceWriteI2C");
    });
    return createAV && readI2C && writeI2C;
}
NSString *DBName(DBMonitor m){return m==Xiaomi ? @"小米" : @"CFORCE";}
static id prop(io_service_t e, NSString *name) {
    return CFBridgingRelease(IORegistryEntryCreateCFProperty(e,(__bridge CFStringRef)name,kCFAllocatorDefault,0));
}
static NSString *connector(io_service_t e,BOOL av){
    io_string_t path;
    if (IORegistryEntryGetPath(e,kIOServicePlane,path)!=KERN_SUCCESS) return nil;
    for (NSString *node in [[NSString stringWithUTF8String:path] componentsSeparatedByString:@"/"]) {
        if (![node hasPrefix:@"dispext"]) continue;
        NSString *delimiter=av ? @":dcpav-service-epic:" : @"@";
        if ([node containsString:delimiter]) return [node componentsSeparatedByString:delimiter].firstObject;
    }
    return nil;
}
static io_service_t portFor(DBMonitor m, DBState *state){
    if(state)*state=DBUnavailable;
    int vendor=m==Xiaomi?0x61a9:0x3092, model=m==Xiaomi?0x300c:0xd014;
    if (m!=Xiaomi && m!=CForce) return 0;
    io_iterator_t it=0;
    if(IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("IOMobileFramebufferShim"),&it))return 0;
    int count=0; NSString *wanted=nil;
    for(io_service_t e;(e=IOIteratorNext(it));IOObjectRelease(e)){
        NSDictionary *attrs=prop(e,@"DisplayAttributes");
        NSDictionary *p=attrs[@"ProductAttributes"];
        if([p[@"LegacyManufacturerID"] intValue]==vendor && [p[@"ProductID"] intValue]==model){
            wanted=connector(e,NO); count++;
        }
    }
    BOOL valid=IOIteratorIsValid(it);
    IOObjectRelease(it);
    if(valid && count==0 && state)*state=DBAbsent;
    if (!valid || count!=1 || !wanted.length)return 0;
    if(IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("DCPAVServiceProxy"),&it))return 0;
    io_service_t hit=0; count=0;
    for(io_service_t e;(e=IOIteratorNext(it));IOObjectRelease(e)){
        if([prop(e,@"Location") isEqual:@"External"] && [wanted isEqual:connector(e,YES)]){
            if(!hit){ IOObjectRetain(e); hit=e; } count++;
        }
    }
    valid=IOIteratorIsValid(it);
    IOObjectRelease(it);
    if (!valid || count!=1) {if(hit)IOObjectRelease(hit);return 0;}
    return hit;
}
#ifdef DB_TEST
static CFTypeRef openDevice(DBMonitor m) CF_RETURNS_RETAINED;
static CFTypeRef openDevice(DBMonitor m){
    if(!ready()) return NULL;
    io_service_t port=portFor(m,NULL);
    if(!port) return NULL;
    CFTypeRef dev=createAV(kCFAllocatorDefault,port);
    IOObjectRelease(port);
    return dev;
}
#endif
static uint8_t check(uint8_t seed,const uint8_t *bytes,int n){
    for(int i=0;i<n;i++)seed^=bytes[i];
    return seed;
}
static BOOL query(CFTypeRef dev,uint8_t code,DBLevel *out){
    uint8_t q[]={0x82,1,code,0}; q[3]=check(0x6e^0x51,q,3);
    for(int k=0;k<3;k++){
        if(k)usleep(65000);
        uint8_t a[11]={0};
        if(writeI2C(dev,0x37,0x51,q,sizeof q)!=0)continue;
        usleep(50000+35000*k);
        if(readI2C(dev,0x37,0,a,sizeof a)!=0)continue;
#ifdef DB_DIAGNOSTIC
        for(int i=0;i<11;i++)fprintf(stderr,"%02x ",a[i]); fprintf(stderr,"\n");
#endif
        if(a[0]!=0x6e || a[1]!=0x88 || a[2]!=2 || a[4]!=code || check(0x50,a,11))continue;
        if(a[3]!=0)return NO;
        int hi=a[6]*256+a[7],cur=a[8]*256+a[9];
        if(hi<1 || cur>hi)continue;
        *out=(DBLevel){cur,hi};return YES;
    }
    return NO;
}
#ifdef DB_TEST
static BOOL getVCP(DBMonitor m,int code,DBLevel *out){
    CFTypeRef d=openDevice(m); if(!d)return NO;
    BOOL ok=query(d,code,out);
    CFRelease(d);
    return ok;
}
BOOL DBRead(DBMonitor m, DBLevel *out){return getVCP(m,0x10,out);}
BOOL DBReadContrast(DBMonitor m, DBLevel *out){return getVCP(m,0x12,out);}
#endif
static BOOL writeValue(CFTypeRef dev, int target) {
    if (target<0 || target>100) return NO;
    uint8_t q[]={0x84,0x03,0x10,0,(uint8_t)target,0};
    q[5]=check(0x6e^0x51,q,5);
    return writeI2C(dev,0x37,0x51,q,sizeof q)==0;
}
static CFTypeRef boundDevice(DBMonitor m,uint64_t *identity,DBState *state) CF_RETURNS_RETAINED;
static CFTypeRef boundDevice(DBMonitor m,uint64_t *identity,DBState *state){
    if(!ready())return NULL;
    io_service_t port=portFor(m,state);
    if(!port)return NULL;
    uint64_t idNow=0;
    CFTypeRef d=NULL;
    if(IORegistryEntryGetRegistryEntryID(port,&idNow)==KERN_SUCCESS && idNow &&
        (*identity==0 || *identity==idNow)){
        *identity=idNow;
        d=createAV(kCFAllocatorDefault,port);
    }
    IOObjectRelease(port);
    return d;
}
DBState DBInspect(DBMonitor m, DBReading *reading) {
    DBReading r={0};
    DBState state=DBUnavailable;
    CFTypeRef dev=boundDevice(m,&r.portID,&state);
    if(!dev)return state;
    BOOL ok=query(dev,0x10,&r.level);
    CFRelease(dev);
    if(!ok)return DBNoResponse;
    if(r.level.maximum!=100)return DBInvalidRange;
    *reading=r;
    return DBValid;
}
BOOL DBGet(DBMonitor m, DBReading *reading) {
    return DBInspect(m,reading)==DBValid;
}
BOOL DBPreview(DBMonitor m, uint64_t portID, int target) {
    if(!portID || target<0 || target>100)return NO;
    CFTypeRef dev=boundDevice(m,&portID,NULL);
    if(!dev)return NO;
    BOOL ok=writeValue(dev,target);
    CFRelease(dev);
    return ok;
}
#ifdef DB_TEST
static BOOL applyBrightness(CFTypeRef dev, DBLevel before, int target, DBLevel *out) {
    DBLevel actual={0};
    if (before.maximum!=100 || target<0 || target>before.maximum ||
        !query(dev,0x10,&actual) || actual.maximum!=before.maximum || actual.value!=before.value) return NO;
    if (actual.value==target){ *out=actual;return YES; }
    usleep(40000);
    if(!writeValue(dev,target))return NO;
    for(int j=0;j<3;j++){
        usleep(90000);
        if(query(dev,0x10,&actual) && actual.maximum==before.maximum && actual.value==target){
            *out=actual;
            return YES;
        }
    }
    return NO;
}
BOOL DBSet(DBMonitor m, DBLevel before, int target, DBLevel *out) {
    CFTypeRef d=openDevice(m);
    if(!d)return NO;
    BOOL ok=applyBrightness(d,before,target,out);
    CFRelease(d);
    return ok;
}
#endif

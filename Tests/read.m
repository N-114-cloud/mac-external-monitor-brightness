#import "DDC.h"
int main(void){@autoreleasepool{
    int bad=0;
    for(int i=0;i<2;i++){
        DBLevel v={0},c={0};
        BOOL ok=DBRead(i,&v);
        BOOL contrast=DBReadContrast(i,&c);
        printf("%s brightness %d %d/%d, contrast %d %d/%d\n",DBName(i).UTF8String,ok,v.value,v.maximum,contrast,c.value,c.maximum);
        if(!ok)bad++;
    }return bad;
}}

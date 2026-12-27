// Session-scoped AC-only idle sleep prevention; does not override lid/thermal policy.
#import <IOKit/pwr_mgt/IOPMLib.h>
#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>
#import <IOKit/IOKitLib.h>
static IOPMAssertionID pdIdleAssertion=0, pdDisplayAssertion=0;
static BOOL pdAC(void){
    CFTypeRef info=IOPSCopyPowerSourcesInfo();if(!info)return NO;
    CFStringRef source=IOPSGetProvidingPowerSourceType(info);
    BOOL ac=source&&CFEqual(source,CFSTR(kIOPSACPowerValue));CFRelease(info);return ac;
}
static void pdPowerRelease(void){
    if(pdIdleAssertion){IOPMAssertionRelease(pdIdleAssertion);pdIdleAssertion=0;}
    if(pdDisplayAssertion){IOPMAssertionRelease(pdDisplayAssertion);pdDisplayAssertion=0;}
}
static void pdPowerTick(void){
    static double next=0;static int previous=-1, previousLid=-2;
    double now=monotonicSeconds();if(now<next)return;next=now+1;
    BOOL ac=pdAC();
    if(previous!=ac){
        previous=ac;pdPowerRelease();
        if(ac){
            IOReturn a=IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep,kIOPMAssertionLevelOn,CFSTR("PersonalDisplay AC streaming"),&pdIdleAssertion);
            IOReturn b=IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep,kIOPMAssertionLevelOn,CFSTR("PersonalDisplay active virtual display"),&pdDisplayAssertion);
            if(a!=kIOReturnSuccess)pdIdleAssertion=0;if(b!=kIOReturnSuccess)pdDisplayAssertion=0;
            fprintf(stderr,"[POWER] AC connected | idle assertion=%d | display assertion=%d | lid policy remains macOS-controlled\n",a,b);
        }else fprintf(stderr,"[POWER] Battery | sleep assertions released\n");
    }
    io_service_t root=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOPMrootDomain"));
    int lid=-1;
    if(root){CFTypeRef value=IORegistryEntryCreateCFProperty(root,CFSTR("AppleClamshellState"),kCFAllocatorDefault,0);if(value){if(CFGetTypeID(value)==CFBooleanGetTypeID())lid=CFBooleanGetValue((CFBooleanRef)value);CFRelease(value);}IOObjectRelease(root);}
    if(lid!=previousLid){previousLid=lid;fprintf(stderr,"[POWER] Lid: %s | AC: %s\n",lid<0?"unknown":lid?"closed":"open",ac?"yes":"no");}
}

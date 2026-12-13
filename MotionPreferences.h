#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import "MotionGate.h"

#define MR_PREFS CFSTR("com.mystery.motionringer")
#define MR_ENABLED CFSTR("MotionRingerEnabled")
#define MR_MOVING_DELAY CFSTR("MovingDelay")
#define MR_STILL_DELAY CFSTR("StillDelay")
#define MR_HAPTICS CFSTR("RingerHaptic")
#define MR_CHANGED CFSTR("com.mystery.motionringer/preferences-changed")

static inline Boolean MRSync(void) {
    return CFPreferencesSynchronize(MR_PREFS, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static inline CFPropertyListRef MRReadValue(CFStringRef key) {
    return CFPreferencesCopyValue(key, MR_PREFS, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static inline BOOL MRReadToggle(CFStringRef key) {
    CFPropertyListRef value = MRReadValue(key);
    const BOOL on = value && CFGetTypeID(value) == CFBooleanGetTypeID() && CFBooleanGetValue(value);
    if (value) CFRelease(value);
    return on;
}
static inline unsigned MRReadDelay(CFStringRef key, MRState state) {
    CFPropertyListRef value = MRReadValue(key);
    double seconds = MRDelay(state);
    if (value && CFGetTypeID(value) == CFNumberGetTypeID()) {
        if (!CFNumberGetValue(value, kCFNumberDoubleType, &seconds)) seconds = MRDelay(state);
    }
    if (value) CFRelease(value);
    return MRNormalizeDelay(state, seconds);
}

#import <UIKit/UIKit.h>
#import <CoreMotion/CoreMotion.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <MobileGestalt/MobileGestalt.h>
#import <substrate.h>
#include <notify.h>
#import "../MotionGate.h"
#import "../MotionPreferences.h"
#ifndef ST_ENERGY_SCOPE
#define ST_ENERGY_SCOPE(label) ((void)0)
#endif

static CMMotionActivityManager *Motion;
static dispatch_source_t PendingTimer;
static MRGate Gate;
static MRRingerLease Lease;
static uint64_t MotionGeneration, TimerGeneration;
static NSUInteger Writes;
static BOOL Armed, HapticsEnabled;
static unsigned MovingDelay = 8, StillDelay = 25;
static NSUInteger HapticsRequested;
static NSTimeInterval PendingSince;
static BOOL SwitchObserverReady;
static void ApplySettings(void);

static MRSwitch PhysicalSwitch(void) {
    if (!SwitchObserverReady) return MRSwitchUnknown;
    id app = UIApplication.sharedApplication;
    if (![app respondsToSelector:@selector(ringerSwitchState)]) return MRSwitchUnknown;
    int position = ((int (*)(id, SEL))objc_msgSend)(app, @selector(ringerSwitchState));
    return MRDecodeSwitch(true, position);
}

// Observe only the physical switch callback. SpringBoard owns handling the event;
// the software mute cache is not a substitute for the switch position.
static void (*OriginalSwitchEvent)(id, SEL, void *);
static void SwitchEvent(id app, SEL selector, void *event) {
    OriginalSwitchEvent(app, selector, event);
    if (NSThread.isMainThread) {
        if (Armed) ApplySettings();
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{ if (Armed) ApplySettings(); });
    }
}

static void InstallSwitchObserver(void) {
    if (SwitchObserverReady || !MGGetBoolAnswer(CFSTR("ringer-switch"))) return;
    Class cls = NSClassFromString(@"SpringBoard");
    Method getter = class_getInstanceMethod(cls, @selector(ringerSwitchState));
    char type[32] = {0};
    if (!getter || method_getNumberOfArguments(getter) != 2) return;
    method_getReturnType(getter, type, sizeof(type));
    if (strcmp(type, @encode(int)) != 0) return;
    SEL selector = @selector(_handleRingerSwitchEvent:);
    Method handler = class_getInstanceMethod(cls, selector);
    if (!handler) {
        selector = @selector(_ringerChanged:);
        handler = class_getInstanceMethod(cls, selector);
    }
    if (!handler || method_getNumberOfArguments(handler) != 3) return;
    method_getReturnType(handler, type, sizeof(type));
    if (strcmp(type, @encode(void)) != 0) return;
    method_getArgumentType(handler, 2, type, sizeof(type));
    if (type[0] != '^') return;
    MSHookMessageEx(cls, selector, (IMP)SwitchEvent, (IMP *)&OriginalSwitchEvent);
    SwitchObserverReady = OriginalSwitchEvent != NULL;
}

// Resolve the exact signatures before calling private ringer methods.
// iOS 17 uses the explicit no-feedback setter; older releases use one argument.
static BOOL HasRingerGetter(id ringer) {
    return [ringer respondsToSelector:@selector(isRingerMuted)] ||
           [ringer respondsToSelector:@selector(_accessibilityIsRingerMuted)];
}

static id RingerController(void) {
    id application = UIApplication.sharedApplication;
    SEL resolve = @selector(ringerControl);
    if (![application respondsToSelector:resolve]) return nil;
    id ringer = ((id (*)(id, SEL))objc_msgSend)(application, resolve);
    if (!HasRingerGetter(ringer)) return nil;
    if (![ringer respondsToSelector:@selector(setRingerMuted:withFeedback:reason:clientType:)] &&
        ![ringer respondsToSelector:@selector(setRingerMuted:)]) return nil;
    return ringer;
}

static BOOL IsMuted(id ringer) {
    SEL getter = [ringer respondsToSelector:@selector(isRingerMuted)] ?
        @selector(isRingerMuted) : @selector(_accessibilityIsRingerMuted);
    return ((BOOL (*)(id, SEL))objc_msgSend)(ringer, getter);
}

// Client 0 can return without changing the system ringer on iOS 17.
// The software ringer client is accepted by SpringBoard and by observers
// of its normal mute setter; the hardware switch is never impersonated.
static const unsigned MRSoftwareRingerClient = 1u;

static void SetMuted(id ringer, BOOL muted) {
    ST_ENERGY_SCOPE("MotionRinger.SetMuted");
    SEL modern = @selector(setRingerMuted:withFeedback:reason:clientType:);
    if ([ringer respondsToSelector:modern]) {
        ((void (*)(id, SEL, BOOL, BOOL, id, unsigned))objc_msgSend)(ringer,
            modern, muted, NO, @"MotionRinger", MRSoftwareRingerClient);
    } else if ([ringer respondsToSelector:@selector(setRingerMuted:)]) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(ringer, @selector(setRingerMuted:), muted);
    }
}

static void CancelTimer(void) {
    TimerGeneration++;
    if (PendingTimer) {
        dispatch_source_cancel(PendingTimer);
        PendingTimer = nil;
    }
}

static void StopMonitoring(MRSwitch position) {
    MotionGeneration++;
    CancelTimer();
    if (!Motion) return;
    [Motion stopActivityUpdates];
    Motion = nil;
    Gate = (MRGate){0};
    id ringer = RingerController();
    if (ringer && MRShouldRestore(Lease, IsMuted(ringer), position)) SetMuted(ringer, Lease.originalMuted);
    Lease = (MRRingerLease){0};
}

static BOOL MayContinue(void) {
    if (MRPolicyForSwitch(Armed, PhysicalSwitch(), NSProcessInfo.processInfo.lowPowerModeEnabled)
            != MRTrackMotion || CMMotionActivityManager.authorizationStatus != CMAuthorizationStatusAuthorized) {
        ApplySettings();
        return NO;
    }
    return YES;
}

static void ArmPendingTimer(MRState observed, uint64_t generation) {
    CancelTimer();
    double remaining = MRRemainingDelay(observed == MRMoving ? MovingDelay : StillDelay,
        NSProcessInfo.processInfo.systemUptime-PendingSince);
    const uint64_t thisTimer = TimerGeneration;
    PendingTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    if (!PendingTimer) { Gate.pending = MRUnknown; return; }
    dispatch_source_set_timer(PendingTimer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(remaining*NSEC_PER_SEC)),
                              DISPATCH_TIME_FOREVER, NSEC_PER_SEC);
    dispatch_source_set_event_handler(PendingTimer, ^{
        ST_ENERGY_SCOPE("MotionRinger.ApplyTransition");
        if (!Motion || MotionGeneration != generation || TimerGeneration != thisTimer) return;
        CancelTimer();
        // Re-read at commit time: a flip during the delay must veto a stale unmute.
        if (!MayContinue()) return;
        MRState previous = Gate.accepted;
        if (!MRAccept(&Gate, observed)) return;
        id ringer = RingerController();
        if (!ringer) { Gate.accepted = previous; return; }
        BOOL current = IsMuted(ringer);
        BOOL desired = observed == MRStill;
        MRNoteActual(&Lease, current);
        if (current == desired) return;
        uint64_t writeGeneration = TimerGeneration;
        void (^confirm)(void) = ^{
            if (!Motion || MotionGeneration != generation || TimerGeneration != writeGeneration ||
                Gate.accepted != observed || !MayContinue()) return;
            id activeRinger = RingerController();
            if (!activeRinger || activeRinger != ringer || IsMuted(activeRinger) != desired) {
                // A fresh motion observation may retry; don't poll or treat
                // a rejected write as an applied motion state.
                Gate.accepted = previous;
                return;
            }
            MRNoteWrite(&Lease, desired);
            Writes++;
            if (HapticsEnabled) {
                // No generator, preparation, or system sound on the default path.
                UIImpactFeedbackGenerator *feedback = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
                [feedback impactOccurred];
                HapticsRequested++;
            }
        };
        SetMuted(ringer, desired);
        if (IsMuted(ringer) == desired) confirm();
        else {
            // The audio service can apply the write asynchronously. Check
            // it once, without a repeating timer or any speculative feedback.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC),
                           dispatch_get_main_queue(), confirm);
        }
    });
    dispatch_resume(PendingTimer);
}

static void HandleActivity(CMMotionActivity *activity, uint64_t generation) {
    ST_ENERGY_SCOPE("MotionRinger.HandleActivity");
    if (!Motion || generation != MotionGeneration) return;
    if (!MayContinue()) return;
    MRState observed = MRClassification(activity && activity.confidence >= CMMotionActivityConfidenceMedium,
        activity.unknown, activity.stationary, activity.walking, activity.running, activity.cycling, activity.automotive);
    MROperation result = MRDecide(&Gate, observed);
    if (result == MRKeep) return;
    if (result == MRCancel) { CancelTimer(); return; }
    PendingSince = NSProcessInfo.processInfo.systemUptime;
    ArmPendingTimer(observed,generation);
}


static void ApplySettings(void) {
    MRSwitch position = PhysicalSwitch();
    MRPolicy policy = MRPolicyForSwitch(Armed, position, NSProcessInfo.processInfo.lowPowerModeEnabled);
    if (policy != MRTrackMotion) {
        StopMonitoring(position);
        if (policy == MRForceSilent) {
            id ringer = RingerController();
            if (ringer && !IsMuted(ringer)) SetMuted(ringer, YES);
        }
        return;
    }
    if (!RingerController() || !CMMotionActivityManager.isActivityAvailable ||
        CMMotionActivityManager.authorizationStatus != CMAuthorizationStatusAuthorized) {
        StopMonitoring(position);
        return;
    }
    if (Motion) return;
    Motion = [CMMotionActivityManager new];
    const uint64_t generation = ++MotionGeneration;
    [Motion startActivityUpdatesToQueue:NSOperationQueue.mainQueue withHandler:^(CMMotionActivity *activity) {
        HandleActivity(activity, generation);
    }];
}

static void ReloadEnabled(void) {
    ST_ENERGY_SCOPE("MotionRinger.ReloadPreferences");
    MRSync();
    Armed = MRReadToggle(MR_ENABLED);
    if (Armed) InstallSwitchObserver();
    HapticsEnabled = MRReadToggle(MR_HAPTICS);
    unsigned nextMoving = MRReadDelay(MR_MOVING_DELAY,MRMoving);
    unsigned nextStill = MRReadDelay(MR_STILL_DELAY,MRStill);
    BOOL pendingDelayChanged = (Gate.pending == MRMoving && MovingDelay != nextMoving) ||
                               (Gate.pending == MRStill && StillDelay != nextStill);
    MovingDelay = nextMoving;
    StillDelay = nextStill;
    ApplySettings();
    if (Motion && Gate.pending != MRUnknown && pendingDelayChanged)
        ArmPendingTimer(Gate.pending, MotionGeneration);
}

// Read-only, local state for verifying the tweak; never logs or stores movements.
@interface MRMotionRingerStatus : NSObject
+ (NSInteger)physicalSwitchState;
+ (BOOL)isMonitoring;
+ (NSInteger)confirmedState;
+ (NSInteger)pendingState;
+ (NSUInteger)ringerWrites;
+ (NSUInteger)movingDelay;
+ (NSUInteger)stillDelay;
+ (BOOL)hapticsEnabled;
+ (NSUInteger)hapticsRequested;
@end
@implementation MRMotionRingerStatus
+ (NSInteger)physicalSwitchState { return PhysicalSwitch(); }
+ (BOOL)isMonitoring { return Motion != nil; }
+ (NSInteger)confirmedState { return Gate.accepted; }
+ (NSInteger)pendingState { return Gate.pending; }
+ (NSUInteger)ringerWrites { return Writes; }
+ (NSUInteger)movingDelay { return MovingDelay; }
+ (NSUInteger)stillDelay { return StillDelay; }
+ (BOOL)hapticsEnabled { return HapticsEnabled; }
+ (NSUInteger)hapticsRequested { return HapticsRequested; }
@end

static void SettingsChanged(CFNotificationCenterRef center, void *observer,
                            CFNotificationName name, const void *object, CFDictionaryRef userInfo) {
    (void)center; (void)observer; (void)name; (void)object; (void)userInfo;
    dispatch_async(dispatch_get_main_queue(), ^{ ReloadEnabled(); });
}

__attribute__((constructor)) static void InitializeMotionRinger(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) { ReloadEnabled(); }];
        [NSNotificationCenter.defaultCenter addObserverForName:NSProcessInfoPowerStateDidChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) { ApplySettings(); }];
        // Software ringer notifications never enable motion or change the hardware
        // position. Only reassert an enabled physical Silent after a software unmute.
        int token;
        notify_register_dispatch("com.apple.springboard.ringerstate", &token, dispatch_get_main_queue(),
            ^(__unused int note) {
                if (Armed && PhysicalSwitch() == MRSwitchSilent) ApplySettings();
            });
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, SettingsChanged,
            MR_CHANGED, NULL, CFNotificationSuspensionBehaviorCoalesce);
        ReloadEnabled();
    });
}

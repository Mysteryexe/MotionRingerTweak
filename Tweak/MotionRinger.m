#import <UIKit/UIKit.h>
#import <CoreMotion/CoreMotion.h>
#import <objc/runtime.h>
#import <objc/message.h>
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

static void SetMuted(id ringer, BOOL muted) {
    ST_ENERGY_SCOPE("MotionRinger.SetMuted");
    SEL modern = @selector(setRingerMuted:withFeedback:reason:clientType:);
    if ([ringer respondsToSelector:modern]) {
        ((void (*)(id, SEL, BOOL, BOOL, id, unsigned))objc_msgSend)(ringer,
            modern, muted, NO, @"MotionRinger", 0u);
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

static void StopMonitoring(void) {
    MotionGeneration++;
    CancelTimer();
    if (!Motion) return;
    [Motion stopActivityUpdates];
    Motion = nil;
    Gate = (MRGate){0};
    id ringer = RingerController();
    if (ringer && MRShouldRestore(Lease, IsMuted(ringer))) SetMuted(ringer, Lease.originalMuted);
    Lease = (MRRingerLease){0};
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
        if (CMMotionActivityManager.authorizationStatus != CMAuthorizationStatusAuthorized ||
            NSProcessInfo.processInfo.lowPowerModeEnabled) {
            StopMonitoring();
            return;
        }
        if (!MRAccept(&Gate, observed)) return;
        id ringer = RingerController();
        if (!ringer) return;
        BOOL current = IsMuted(ringer);
        BOOL desired = observed == MRStill;
        MRNoteActual(&Lease, current);
        if (current == desired) return;
        SetMuted(ringer, desired);
        if (IsMuted(ringer) == desired) {
            MRNoteWrite(&Lease, desired);
            Writes++;
            if (HapticsEnabled) {
                // No generator, preparation, or system sound on the default path.
                UIImpactFeedbackGenerator *feedback = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
                [feedback impactOccurred];
                HapticsRequested++;
            }
        }
    });
    dispatch_resume(PendingTimer);
}

static void HandleActivity(CMMotionActivity *activity, uint64_t generation) {
    ST_ENERGY_SCOPE("MotionRinger.HandleActivity");
    if (!Motion || generation != MotionGeneration) return;
    if (CMMotionActivityManager.authorizationStatus != CMAuthorizationStatusAuthorized ||
        NSProcessInfo.processInfo.lowPowerModeEnabled) {
        StopMonitoring();
        return;
    }
    MRState observed = MRClassification(activity && activity.confidence >= CMMotionActivityConfidenceMedium,
        activity.unknown, activity.stationary, activity.walking, activity.running, activity.cycling, activity.automotive);
    MROperation result = MRDecide(&Gate, observed);
    if (result == MRKeep) return;
    if (result == MRCancel) { CancelTimer(); return; }
    PendingSince = NSProcessInfo.processInfo.systemUptime;
    ArmPendingTimer(observed,generation);
}


static void ApplySettings(void) {
    if (!Armed || NSProcessInfo.processInfo.lowPowerModeEnabled) {
        StopMonitoring();
        return;
    }
    if (Motion) return;
    if (!RingerController() || !CMMotionActivityManager.isActivityAvailable ||
        CMMotionActivityManager.authorizationStatus != CMAuthorizationStatusAuthorized) return;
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
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, SettingsChanged,
            MR_CHANGED, NULL, CFNotificationSuspensionBehaviorCoalesce);
        ReloadEnabled();
    });
}

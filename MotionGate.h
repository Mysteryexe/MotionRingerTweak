#ifndef MOTIONRINGER_GATE_H
#define MOTIONRINGER_GATE_H
#include <stdbool.h>
#include <math.h>

// This is the physical switch, never the software ringer's mute flag.
typedef enum { MRSwitchUnknown = -1, MRSwitchSilent = 0, MRSwitchRing = 1 } MRSwitch;
typedef enum { MRInactive, MRForceSilent, MRTrackMotion } MRPolicy;

static inline MRSwitch MRDecodeSwitch(bool available, int raw) {
    if (!available) return MRSwitchUnknown;
    if (raw == 0) return MRSwitchSilent;
    return raw == 1 ? MRSwitchRing : MRSwitchUnknown;
}

static inline MRPolicy MRPolicyForSwitch(bool enabled, MRSwitch position, bool lowPower) {
    if (!enabled) return MRInactive;
    if (position == MRSwitchSilent) return MRForceSilent;
    return position == MRSwitchRing && !lowPower ? MRTrackMotion : MRInactive;
}

typedef enum { MRUnknown, MRMoving, MRStill } MRState;
typedef enum { MRKeep, MRCancel, MRArm } MROperation;
typedef struct { MRState accepted; MRState pending; } MRGate;

static inline MRState MRClassification(bool usableConfidence, bool unknown, bool stationary,
                                       bool walking, bool running, bool cycling, bool automotive) {
    if (!usableConfidence || unknown) return MRUnknown;
    // Core Motion can report both automotive and stationary at a red light.
    if (stationary) return MRStill;
    return (walking || running || cycling || automotive) ? MRMoving : MRUnknown;
}

static inline unsigned MRDelay(MRState s) {
    return s == MRMoving ? 8u : (s == MRStill ? 25u : 0u);
}

static inline unsigned MRDelayMinimum(MRState s) { return s == MRMoving ? 3u : 8u; }
static inline unsigned MRDelayMaximum(MRState s) { return s == MRMoving ? 60u : 120u; }

static inline unsigned MRNormalizeDelay(MRState s, double value) {
    if (!isfinite(value)) return MRDelay(s);
    unsigned lo=MRDelayMinimum(s), hi=MRDelayMaximum(s);
    if (value <= lo) return lo;
    if (value >= hi) return hi;
    return (unsigned)(value + 0.5);
}

static inline double MRRemainingDelay(unsigned seconds, double elapsed) {
    return elapsed >= seconds ? 0.0 : seconds - (elapsed > 0.0 ? elapsed : 0.0);
}

static inline MROperation MRDecide(MRGate *gate, MRState s) {
    if (s == MRUnknown || s == gate->accepted) {
        bool pending = gate->pending != MRUnknown;
        gate->pending = MRUnknown;
        return pending ? MRCancel : MRKeep;
    }
    if (s == gate->pending) return MRKeep;
    gate->pending = s;
    return MRArm;
}

static inline bool MRAccept(MRGate *gate, MRState s) {
    if (s == MRUnknown || s != gate->pending) return false;
    gate->pending = MRUnknown;
    gate->accepted = s;
    return true;
}

// Track only writes owned by the tweak. A manual change is the new baseline.
typedef struct { bool originalMuted; bool lastAutoMuted; bool owns; } MRRingerLease;
static inline void MRNoteActual(MRRingerLease *lease, bool muted) {
    if (!lease->owns || muted != lease->lastAutoMuted) {
        lease->originalMuted = muted;
        lease->owns = false;
    }
}
static inline void MRNoteWrite(MRRingerLease *lease, bool muted) {
    lease->lastAutoMuted = muted;
    lease->owns = muted != lease->originalMuted;
}
static inline bool MRShouldRestore(MRRingerLease lease, bool actualMuted, MRSwitch position) {
    return position == MRSwitchRing && lease.owns && actualMuted == lease.lastAutoMuted;
}
#endif

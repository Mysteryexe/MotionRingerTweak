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
    if (unknown) return MRUnknown;
    // The flags are not exclusive. An explicit walk/run is a moving candidate
    // even at low confidence; it must still survive the user's full debounce.
    if (walking || running) return MRMoving;
    if (!usableConfidence) return MRUnknown;
    // Core Motion can report both automotive and stationary at a red light.
    if (stationary) return MRStill;
    return (cycling || automotive) ? MRMoving : MRUnknown;
}

typedef enum { MRActivity, MRFootResume, MRFootPause } MREvidence;
typedef struct {
    double latest;
    bool footResume;
    bool transport;
} MRSignals;

// Separate callbacks can arrive out of order. A stale stationary sample cannot
// cancel a newer walk, and a late foot pause must not silence a moving car.
static inline bool MRMerge(MRSignals *signals, MREvidence source, double when,
                           MRState *state, bool transport) {
    if (!isfinite(when) || when < signals->latest) return false;
    if (source == MRFootResume) {
        signals->footResume = true;
        signals->transport = false;
        *state = MRMoving;
    } else if (source == MRFootPause) {
        if (signals->transport) return false;
        signals->footResume = false;
        *state = MRStill;
    } else {
        if (*state == MRUnknown && signals->footResume) return false;
        if (*state == MRStill || transport) signals->footResume = false;
        signals->transport = transport;
    }
    signals->latest = when;
    return true;
}

// Credit real elapsed activity during delayed delivery, never time accumulated
// while tracking was disabled, and never use a future timestamp.
static inline double MRStartTime(double sample, double started, double now) {
    if (!isfinite(sample) || sample > now) return now;
    if (sample < started) return started > now ? now : started;
    return sample;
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

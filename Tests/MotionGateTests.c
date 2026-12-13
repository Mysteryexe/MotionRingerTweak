#include "../MotionGate.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    assert(MRClassification(true,false,false,true,false,false,false)==MRMoving);
    assert(MRClassification(true,false,false,false,true,false,false)==MRMoving);
    assert(MRClassification(true,false,false,false,false,true,false)==MRMoving);
    assert(MRClassification(true,false,false,false,false,false,true)==MRMoving);
    assert(MRClassification(true,false,true,false,false,false,true)==MRStill);
    assert(MRClassification(true,false,true,false,false,false,false)==MRStill);
    assert(MRClassification(false,false,false,true,false,false,false)==MRMoving);
    assert(MRClassification(true,false,true,true,false,false,false)==MRMoving);
    assert(MRClassification(true,false,true,false,true,false,false)==MRMoving);
    assert(MRClassification(false,false,false,false,false,false,true)==MRUnknown);
    assert(MRClassification(false,true,false,true,false,false,false)==MRUnknown);
    assert(MRClassification(true,true,true,false,false,false,false)==MRUnknown);
    assert(MRClassification(true,false,false,false,false,false,false)==MRUnknown);
    assert(MRDelay(MRMoving)==8 && MRDelay(MRStill)==25);
    assert(MRNormalizeDelay(MRMoving,NAN)==8 && MRNormalizeDelay(MRStill,NAN)==25);
    assert(MRNormalizeDelay(MRMoving,0)==3 && MRNormalizeDelay(MRStill,0)==8);
    assert(MRNormalizeDelay(MRMoving,300)==60 && MRNormalizeDelay(MRStill,300)==120);
    assert(MRNormalizeDelay(MRMoving,8.6)==9 && MRNormalizeDelay(MRStill,25.1)==25);
    assert(MRRemainingDelay(8,3.5)==4.5 && MRRemainingDelay(8,9)==0);
    assert(MRRemainingDelay(25,-1)==25);
    MRGate gate={0};
    assert(MRDecide(&gate,MRMoving)==MRArm);
    assert(MRDecide(&gate,MRMoving)==MRKeep);
    assert(MRDecide(&gate,MRUnknown)==MRCancel);
    assert(!MRAccept(&gate,MRMoving));
    assert(MRDecide(&gate,MRMoving)==MRArm);
    assert(MRAccept(&gate,MRMoving));
    assert(MRDecide(&gate,MRMoving)==MRKeep);
    assert(MRDecide(&gate,MRStill)==MRArm);
    assert(MRDecide(&gate,MRMoving)==MRCancel);
    assert(!MRAccept(&gate,MRStill));
    assert(MRDecide(&gate,MRStill)==MRArm);
    assert(MRAccept(&gate,MRStill));
    assert(MRDecide(&gate,MRStill)==MRKeep);
    MRRingerLease lease={0};
    MRNoteActual(&lease,true); MRNoteWrite(&lease,false);
    assert(MRShouldRestore(lease,false,MRSwitchRing) && !MRShouldRestore(lease,true,MRSwitchRing));
    assert(!MRShouldRestore(lease,false,MRSwitchSilent));
    assert(!MRShouldRestore(lease,false,MRSwitchUnknown));
    MRNoteActual(&lease,true);
    assert(!lease.owns && lease.originalMuted);
    MRNoteWrite(&lease,false); MRNoteWrite(&lease,true);
    assert(!lease.owns);
    // Disabling the tweak or entering Low Power Mode while physically silent
    // must never restore an old Ring baseline, even if an automatic mute owns it.
    MRRingerLease autoMute={0};
    MRNoteActual(&autoMute,false); MRNoteWrite(&autoMute,true);
    assert(MRShouldRestore(autoMute,true,MRSwitchRing));
    assert(!MRShouldRestore(autoMute,true,MRSwitchSilent));
    assert(!MRShouldRestore(autoMute,true,MRSwitchUnknown));
    assert(MRDecodeSwitch(false,0)==MRSwitchUnknown);
    assert(MRDecodeSwitch(false,1)==MRSwitchUnknown);
    assert(MRDecodeSwitch(true,-1)==MRSwitchUnknown);
    assert(MRDecodeSwitch(true,2)==MRSwitchUnknown);
    assert(MRDecodeSwitch(true,0)==MRSwitchSilent);
    assert(MRDecodeSwitch(true,1)==MRSwitchRing);
    for(int low=0;low<2;low++){
        assert(MRPolicyForSwitch(false,MRSwitchSilent,low)==MRInactive);
        assert(MRPolicyForSwitch(false,MRSwitchRing,low)==MRInactive);
        assert(MRPolicyForSwitch(true,MRSwitchSilent,low)==MRForceSilent);
        assert(MRPolicyForSwitch(true,MRSwitchUnknown,low)==MRInactive);
        assert(MRPolicyForSwitch(true,MRSwitchRing,low)==(low?MRInactive:MRTrackMotion));
    }
    // A software mute in Ring mode must not prevent a later movement unmute.
    MRGate moving={.accepted=MRStill};
    assert(MRDecide(&moving,MRMoving)==MRArm);
    assert(MRPolicyForSwitch(true,MRSwitchRing,false)==MRTrackMotion);
    assert(MRAccept(&moving,MRMoving));
    // Reproduce a walk with mixed flags and delayed, out-of-order callbacks.
    MRSignals signals={0};
    MRGate walk={.accepted=MRStill};
    MRState obs=MRClassification(false,false,true,true,false,false,false);
    assert(MRMerge(&signals,MRActivity,100,&obs,false));
    assert(MRDecide(&walk,obs)==MRArm);
    assert(MRMerge(&signals,MRFootResume,101,&obs,false));
    assert(MRDecide(&walk,obs)==MRKeep);
    obs=MRStill; assert(!MRMerge(&signals,MRActivity,99,&obs,false));
    obs=MRUnknown; assert(!MRMerge(&signals,MRActivity,102,&obs,false));
    assert(MRAccept(&walk,MRMoving));
    assert(MRMerge(&signals,MRFootPause,112,&obs,false) && obs==MRStill);
    assert(MRDecide(&walk,obs)==MRArm);
    assert(MRMerge(&signals,MRFootResume,114,&obs,false) && obs==MRMoving);
    assert(MRDecide(&walk,obs)==MRCancel);
    assert(MRMerge(&signals,MRActivity,119,&obs,true));
    assert(!MRMerge(&signals,MRFootPause,120,&obs,false));
    assert(MRStartTime(100,90,107)==100);
    assert(MRStartTime(10,90,107)==90);
    assert(MRStartTime(120,90,107)==107);
    assert(MRStartTime(NAN,90,107)==107);
    assert(MRRemainingDelay(8,107-MRStartTime(100,90,107))==1);
    puts("Motion, walking recovery, delayed delivery, physical switch and ringer ownership passed.");
    return 0;
}

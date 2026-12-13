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
    assert(MRClassification(false,false,false,true,false,false,false)==MRUnknown);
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
    assert(MRShouldRestore(lease,false) && !MRShouldRestore(lease,true));
    MRNoteActual(&lease,true);
    assert(!lease.owns && lease.originalMuted);
    MRNoteWrite(&lease,false); MRNoteWrite(&lease,true);
    assert(!lease.owns);
    puts("Motion classification, debounce and manual ringer ownership passed.");
    return 0;
}

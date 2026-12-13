include $(THEOS)/makefiles/common.mk
TWEAK_NAME = MotionRinger
MotionRinger_FILES = MotionRinger.m
MotionRinger_CFLAGS = -fobjc-arc -O2 -Wall -Wextra
MotionRinger_FRAMEWORKS = UIKit CoreMotion
MotionRinger_LIBRARIES = MobileGestalt substrate
ifneq ($(MR_DIAGNOSTICS_INCLUDE),)
MotionRinger_CFLAGS += -include "$(MR_DIAGNOSTICS_INCLUDE)"
endif
include $(THEOS_MAKE_PATH)/tweak.mk

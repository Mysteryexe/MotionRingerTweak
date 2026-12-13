include $(THEOS)/makefiles/common.mk
BUNDLE_NAME = MotionRingerPrefs
MotionRingerPrefs_FILES = MRRootController.m
MotionRingerPrefs_CFLAGS = -fobjc-arc -O2
MotionRingerPrefs_FRAMEWORKS = UIKit
MotionRingerPrefs_PRIVATE_FRAMEWORKS = Preferences
MotionRingerPrefs_INSTALL_PATH = /Library/PreferenceBundles
MEXTOOLS_BUNDLE := $(BUNDLE_NAME)
MEXTOOLS_PATH ?= $(THEOS)/vendor/libMysteryexeTools
ifneq ($(wildcard $(MEXTOOLS_PATH)/theos/mysteryexe-tools.mk),)
include $(MEXTOOLS_PATH)/theos/mysteryexe-tools.mk
MotionRingerPrefs_CFLAGS += -DMR_THEME=1
else
MotionRingerPrefs_FRAMEWORKS += QuartzCore
MotionRingerPrefs_EXTRA_FRAMEWORKS += Cephei CepheiPrefs
MR_NATIVE := 1
endif
include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/MotionRinger.plist$(ECHO_END)
ifeq ($(MR_NATIVE),1)
	$(ECHO_NOTHING)python3 -B native_layout.py "$(THEOS_STAGING_DIR)/Library/PreferenceBundles/MotionRingerPrefs.bundle/Root.plist"$(ECHO_END)
endif

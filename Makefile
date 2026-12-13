export ARCHS = arm64 arm64e
export TARGET = iphone:clang:17.0:15.0
export SYSROOT ?= $(THEOS)/sdks/iPhoneOS14.5.sdk
export THEOS_PACKAGE_SCHEME ?= rootless
-include local.mk
THEOS_DEVICE_IP ?= $(MOTIONRINGER_DEVICE_IP_13)
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk
SUBPROJECTS = Tweak Preferences
include $(THEOS_MAKE_PATH)/aggregate.mk

# Let the child recompute its build schema and package prefix from scratch.
RECURSIVE_ENV = env -u MAKELEVEL -u _THEOS_TOP_INVOCATION_DONE -u THEOS_CURRENT_INSTANCE -u THEOS_CURRENT_TYPE -u THEOS_SCHEMA -u _THEOS_CLEANED_SCHEMA_SET -u DEBUG -u FINALPACKAGE -u FOR_RELEASE -u STRIP -u TARGET_STRIP -u TARGET_STRIP_FLAGS -u SHOULD_STRIP
SCHEME_ENV = $(RECURSIVE_ENV) -u THEOS_PACKAGE_SCHEME -u THEOS_PACKAGE_INSTALL_PREFIX -u THEOS_PACKAGE_ARCH

.PHONY: release release-install release-rootless release-rootful test 13
.NOTPARALLEL: release-rootless release-rootful
release:
	+$(RECURSIVE_ENV) $(MAKE) clean FINALPACKAGE=1 DEBUG=0
	+$(RECURSIVE_ENV) $(MAKE) -j1 package FINALPACKAGE=1 DEBUG=0 STRIP=1 TARGET_STRIP_FLAGS="-x -S" ADDITIONAL_LDFLAGS="-Wl,-S"
	python3 -B Tests/verify_deb.py $(if $(filter rootless,$(THEOS_PACKAGE_SCHEME)),rootless,rootful)

release-rootless:
	+$(SCHEME_ENV) $(MAKE) release THEOS_PACKAGE_SCHEME=rootless THEOS_PACKAGE_INSTALL_PREFIX=/var/jb

release-rootful:
	+$(SCHEME_ENV) $(MAKE) release THEOS_PACKAGE_SCHEME= THEOS_PACKAGE_INSTALL_PREFIX=

release-install: release
	+$(MAKE) install THEOS_DEVICE_IP="$(THEOS_DEVICE_IP)"

test:
	@out=$$(mktemp); trap 'rm -f "$$out"' EXIT; \
	cc -std=c11 -Wall -Wextra -Werror Tests/MotionGateTests.c -o "$$out" && "$$out"

13:
	@:

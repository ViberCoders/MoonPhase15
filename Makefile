export THEOS_PACKAGE_SCHEME = rootless
export TARGET := iphone:clang:15.6:15.0
export ARCHS = arm64
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = MoonPhase15
MoonPhase15_FILES = Tweak.m MPMoon.c MPSettings.m MPRender.m MPStatus.m MPLock.m MPDetails.m MPEffects.c
MoonPhase15_CFLAGS = -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter
MoonPhase15_FRAMEWORKS = Foundation UIKit QuartzCore CoreGraphics
MoonPhase15_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += prefs
include $(THEOS_MAKE_PATH)/aggregate.mk

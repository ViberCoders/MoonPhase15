include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = MoonPhase15Prefs
MoonPhase15Prefs_FILES = MPRootListController.m MPCells.m MPPreview.m ../MPMoon.c ../MPSettings.m ../MPRender.m ../MPEffects.c
MoonPhase15Prefs_FRAMEWORKS = UIKit CoreGraphics CoreLocation
MoonPhase15Prefs_PRIVATE_FRAMEWORKS = Preferences
MoonPhase15Prefs_INSTALL_PATH = /Library/PreferenceBundles
MoonPhase15Prefs_CFLAGS = -fobjc-arc -Wall -Werror -I..

include $(THEOS_MAKE_PATH)/bundle.mk

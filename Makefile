export TARGET = iphone:clang:15.6:15.0
export ARCHS = arm64
export THEOS_PACKAGE_SCHEME = rootless
export FINALPACKAGE = 1

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TweakMyIcons
TweakMyIcons_FILES = Tweak.x shared/TMIStore.m
TweakMyIcons_CFLAGS = -fobjc-arc -Ishared
TweakMyIcons_FRAMEWORKS = UIKit

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += prefs
include $(THEOS_MAKE_PATH)/aggregate.mk

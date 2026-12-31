include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = TweakMyIconsPrefs
TweakMyIconsPrefs_FILES = TMIRootController.m TMIIconController.m TMIPickers.m ../shared/TMIStore.m
TweakMyIconsPrefs_CFLAGS = -fobjc-arc -I../shared
TweakMyIconsPrefs_FRAMEWORKS = UIKit PhotosUI UniformTypeIdentifiers
TweakMyIconsPrefs_PRIVATE_FRAMEWORKS = Preferences
TweakMyIconsPrefs_INSTALL_PATH = /Library/PreferenceBundles

include $(THEOS_MAKE_PATH)/bundle.mk

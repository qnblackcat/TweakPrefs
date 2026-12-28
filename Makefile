TARGET := iphone:clang:26.5:15.0
# Like other jailbreak apps, arm64 only: an arm64e main program is not known to launch everywhere.
# The cost is that a preference bundle built for arm64e alone cannot be loaded.
ARCHS = arm64

INSTALL_TARGET_PROCESSES = TweakPrefs

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = TweakPrefs
TOOL_NAME = tweakprefs-helper

# All of Source, except the two files that only the helper uses.
TweakPrefs_FILES = $(filter-out Source/QTPHelper.m Source/QTPRepack.m,$(wildcard Source/*.m Source/*.x))
TweakPrefs_FRAMEWORKS = UIKit CoreGraphics QuartzCore CoreSpotlight UniformTypeIdentifiers
TweakPrefs_PRIVATE_FRAMEWORKS = Preferences FrontBoardServices SpringBoardServices
TweakPrefs_CFLAGS = -fobjc-arc
# Shown in the About page.
TweakPrefs_RESOURCE_FILES = LICENSE
TweakPrefs_CODESIGN_FLAGS = -Sentitlements.plist

# Does what needs root: some of the Tools tab, exporting packages, and turning tweaks off.
tweakprefs-helper_FILES = Source/QTPHelper.m Source/QTPRepack.m Source/QTPPackage.m Source/QTPDiversion.m
tweakprefs-helper_CFLAGS = -fobjc-arc
tweakprefs-helper_CODESIGN_FLAGS = -Shelper-entitlements.plist
tweakprefs-helper_INSTALL_PATH = /usr/libexec

ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
TweakPrefs_LDFLAGS += -lroothide
tweakprefs-helper_LDFLAGS += -lroothide
endif

include $(THEOS_MAKE_PATH)/application.mk
include $(THEOS_MAKE_PATH)/tool.mk

# Rootless and roothide link different libraries, but the linked binary has the same path for both.
# build.sh clears dylibs and bundles for this reason; the app and its helper have to be cleared here.
before-all::
	$(ECHO_NOTHING)rm -f $(THEOS_OBJ_DIR)/TweakPrefs.app/TweakPrefs $(THEOS_OBJ_DIR)/*/TweakPrefs.app/TweakPrefs $(THEOS_OBJ_DIR)/tweakprefs-helper $(THEOS_OBJ_DIR)/*/tweakprefs-helper$(ECHO_END)

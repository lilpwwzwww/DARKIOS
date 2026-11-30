export THEOS := $(HOME)/theos
TARGET := iphone:clang:latest:14.0
DEBUG = 0
FINALPACKAGE = 1
FOR_RELEASE = 1
THEOS_PACKAGE_FORMAT = deb

export CODESIGN_IPA = 0
export THEOS_CODESIGN = 0
export LC_ALL = C

include $(THEOS)/makefiles/common.mk

ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless

TWEAK_NAME = silenticum

silenticum_FRAMEWORKS = UIKit Foundation Metal MetalKit QuartzCore CoreGraphics

COMMON_FLAGS = -Wno-deprecated-declarations -Wno-unused-variable -Wno-nontrivial-memcall -Wno-unused-private-field -Wno-modules-import-nested-redundant -Wno-uninitialized-const-pointer -Wno-unused-function -Wno-format-security -Wno-error=format-security -Wno-error=unknown-warning-option -Qunused-arguments

silenticum_CFLAGS = -fobjc-arc $(COMMON_FLAGS)
silenticum_CCFLAGS = -std=c++17 $(COMMON_FLAGS)
silenticum_LDFLAGS = -lz -lpthread

silenticum_FILES = PUBG/core/MenuLoad/DrawView.mm \
                PUBG/core/MenuLoad/Menu.mm \
                KeySystem.mm \
                AntiBan.mm \
                PUBG/core/imgui/imgui_impl_metal.mm \
                PUBG/core/imgui/imgui.cpp \
                PUBG/core/imgui/imgui_draw.cpp \
                PUBG/core/imgui/imgui_widgets.cpp \
                PUBG/core/imgui/imgui_tables.cpp \
                gui/mywings/gui.cpp \
                gui/blur/blur.cpp \
                $(wildcard SDK/*.cpp)

_THEOS_TARGET_STRIP = /bin/true
_THEOS_TARGET_CODESIGN = /bin/true
CODESIGN = /bin/true
LDID = /bin/true

include $(THEOS_MAKE_PATH)/tweak.mk

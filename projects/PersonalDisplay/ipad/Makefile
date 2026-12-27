THEOS ?= ../../.theos
TARGET := iphone:clang:8.4.1:8.0
ARCHS := armv7s
FINALPACKAGE = 1
PACKAGE_VERSION = 0.9.1.1
LD64_CLASSIC_DIR = $(THEOS)/toolchain/ld64-classic
PersonalDisplay_LDFLAGS = -fuse-ld=$(LD64_CLASSIC_DIR)/ld
export DYLD_LIBRARY_PATH = $(LD64_CLASSIC_DIR)/lib
include $(THEOS)/makefiles/common.mk
APPLICATION_NAME = PersonalDisplay
PersonalDisplay_FILES = main.m
PersonalDisplay_FRAMEWORKS = UIKit CoreGraphics CoreMedia CoreVideo VideoToolbox CoreImage QuartzCore GLKit OpenGLES
PersonalDisplay_CFLAGS = -fobjc-arc
PersonalDisplay_USE_MODULES = 0
PersonalDisplay_BUNDLE_IDENTIFIER = com.personal.display
PersonalDisplay_RESOURCE_FILES = Info.plist
include $(THEOS_MAKE_PATH)/application.mk

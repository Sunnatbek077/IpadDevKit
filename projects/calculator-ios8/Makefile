THEOS ?= ../../.theos
TARGET := iphone:clang:8.4.1:8.0
ARCHS := armv7s
INSTALL_TARGET_PROCESSES = Calculator
PACKAGE_VERSION = 2.1
FINALPACKAGE = 1
LD64_CLASSIC_DIR = $(THEOS)/toolchain/ld64-classic
Calculator_LDFLAGS = -fuse-ld=$(LD64_CLASSIC_DIR)/ld
export DYLD_LIBRARY_PATH = $(LD64_CLASSIC_DIR)/lib

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = Calculator
Calculator_FILES = main.m
Calculator_FRAMEWORKS = UIKit CoreGraphics QuartzCore
Calculator_CFLAGS = -fobjc-arc $(CALC_FLAGS)
Calculator_USE_MODULES = 0
Calculator_BUNDLE_IDENTIFIER = com.example.calculator-ios8
Calculator_RESOURCE_FILES = Info.plist

include $(THEOS_MAKE_PATH)/application.mk

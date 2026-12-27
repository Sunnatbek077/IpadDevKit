THEOS ?= ../../.theos
TARGET := iphone:clang:8.4.1:8.0
ARCHS := armv7s
INSTALL_TARGET_PROCESSES = HelloIOS8
LD64_CLASSIC_DIR = $(THEOS)/toolchain/ld64-classic
HelloIOS8_LDFLAGS = -fuse-ld=$(LD64_CLASSIC_DIR)/ld
export DYLD_LIBRARY_PATH = $(LD64_CLASSIC_DIR)/lib

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = HelloIOS8
PACKAGE_VERSION = 1.1
HelloIOS8_FILES = main.m
HelloIOS8_FRAMEWORKS = UIKit
HelloIOS8_CFLAGS = -fobjc-arc
HelloIOS8_USE_MODULES = 0
HelloIOS8_BUNDLE_IDENTIFIER = com.example.hello-ios8
HelloIOS8_RESOURCE_FILES = Info.plist

include $(THEOS_MAKE_PATH)/application.mk

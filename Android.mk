#
# SPDX-FileCopyrightText: 2025 The CipherOS Project
# SPDX-License-Identifier: Apache-2.0
#
# Inline kernel builds were removed from CipherOS in vendor/cipher commit
# 310a83a5 ("cipher: build: Drop inline kernel-build system"), which deleted
# build/tasks/kernel.mk -- the makefile that used to install
# $(PRODUCT_OUT)/kernel from TARGET_KERNEL_SOURCE/TARGET_PREBUILT_KERNEL.
#
# Nothing else recreates that file, but build/make still expects it:
#   - core/Makefile bootimage-to-kernel resolves to $(INSTALLED_KERNEL_TARGET),
#     i.e. $(PRODUCT_OUT)/kernel, when assembling boot.img
#   - the vintf packaging rules extract kernel_version.txt from it
# TARGET_PREBUILT_KERNEL alone does not help: CipherOS' core/Makefile has no
# reference to it at all.
#
# So install the prebuilt Image where make looks for it, the way a maintainer is
# expected to ship a kernel on CipherOS. Switching KERNEL_IMAGE here is enough to
# respin boot.img; this rule is evaluated late enough that PRODUCT_OUT is set.
#

LOCAL_PATH := $(call my-dir)

ifeq ($(TARGET_PRODUCT),cipher_miatoll)
KERNEL_IMAGE := $(LOCAL_PATH)/prebuilt/Image

ifneq ($(wildcard $(KERNEL_IMAGE)),)
$(PRODUCT_OUT)/kernel: $(KERNEL_IMAGE)
	$(copy-file-to-target)
endif

# Same story for the dtb: BOARD_INCLUDE_DTB_IN_BOOTIMG makes core/Makefile want
# $(PRODUCT_OUT)/dtb.img (it only knows how to generate one from
# BOARD_PREBUILT_DTBIMAGE_DIR), and the kernel produces a ready-made dtb.img.
DTB_IMAGE := $(LOCAL_PATH)/prebuilt/dtb.img
ifneq ($(wildcard $(DTB_IMAGE)),)
$(PRODUCT_OUT)/dtb.img: $(DTB_IMAGE)
	$(copy-file-to-target)
endif
endif

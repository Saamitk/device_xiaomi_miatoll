#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#

DEVICE_PATH := device/xiaomi/miatoll

# Keep the build local.
# build/make/core/rbe.mk (included from core/config.mk, after board config) is
# what appends rewrapper to CC_WRAPPER/CXX_WRAPPER, and it keys off
# USE_REWRAPPER, not USE_RBE -- so both are pinned here rather than only the one
# that shows up in the config dump. Overriding them at board level wins over an
# exported USE_RBE/USE_REWRAPPER in the shell that a plain 'm bacon' inherits.
# Separately, soong tags rules as remotely eligible regardless of these switches;
# the prebuilt ninja here only accepts the reserved rule bindings, which is
# handled in scripts/build-all.sh (patch_soong_remote_exec /
# patch_blueprint_remote_binding) or by scripts/fix-soong-remote-bindings.sh.
USE_RBE := false
USE_REWRAPPER := false

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a-dotprod
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := cortex-a76

TARGET_2ND_ARCH := arm
# 32-bit variant: armv8-2a is rejected by current build/make
# ("Incorrect TARGET_2ND_ARCH_VARIANT, armv8-2a. Use armv8-a instead.").
# LineageOS' sm6250-common uses armv8-a for the same SoC.
TARGET_2ND_ARCH_VARIANT := armv8-a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := cortex-a76

# HWUI
HWUI_COMPILE_FOR_PERF := true

# Audio
AUDIO_FEATURE_ENABLED_AHAL_EXT := false
AUDIO_FEATURE_ENABLED_DLKM := true
AUDIO_FEATURE_ENABLED_DS2_DOLBY_DAP := false
AUDIO_FEATURE_ENABLED_DTS_EAGLE := false
AUDIO_FEATURE_ENABLED_DYNAMIC_LOG := false
AUDIO_FEATURE_ENABLED_EXT_AMPLIFIER := true
AUDIO_FEATURE_ENABLED_EXTENDED_COMPRESS_FORMAT := true
AUDIO_FEATURE_ENABLED_GEF_SUPPORT := true
AUDIO_FEATURE_ENABLED_HW_ACCELERATED_EFFECTS := false
AUDIO_FEATURE_ENABLED_INSTANCE_ID := true
AUDIO_FEATURE_ENABLED_PROXY_DEVICE := true
AUDIO_FEATURE_ENABLED_SSR := true
AUDIO_FEATURE_ENABLED_SVA_MULTI_STAGE := true
BOARD_SUPPORTS_OPENSOURCE_STHAL := true
BOARD_SUPPORTS_SOUND_TRIGGER := true
BOARD_USES_ALSA_AUDIO := true

# Bootloader
TARGET_BOOTLOADER_BOARD_NAME := atoll
TARGET_NO_BOOTLOADER := true

# Display
TARGET_SCREEN_DENSITY := 440

# Filesystem
TARGET_FS_CONFIG_GEN := $(DEVICE_PATH)/config.fs

# GNSS
BOARD_VENDOR_QCOM_GPS_LOC_API_HARDWARE := default

# Global LTO
TARGET_GLOBAL_LTO := thin
TARGET_GLOBAL_OPTIMIZATION := O3
TARGET_GLOBAL_THINLTO := true

# HIDL
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE += \
    $(DEVICE_PATH)/framework_compatibility_matrix.xml \
    hardware/qcom-caf/common/vendor_framework_compatibility_matrix.xml \
    hardware/xiaomi/vintf/xiaomi_framework_compatibility_matrix.xml
DEVICE_MATRIX_FILE := hardware/qcom-caf/common/compatibility_matrix.xml
DEVICE_MANIFEST_FILE += $(DEVICE_PATH)/manifest.xml

# Jemalloc
MALLOC_SVELTE := true
MALLOC_SVELTE_FOR_LIBC32 := true
DEVICE_MANIFEST_FILE += $(DEVICE_PATH)/hidl/c2_manifest_vendor.xml

# Kernel
# UAPI headers for the CAF HALs (audio/display/ipa) are extracted from the
# SKYNET tree by scripts/build-all.sh kernel into prebuilt/kernel-headers.
# CipherOS' build/soong maps qti_kernel_headers/generated_kernel_headers to
# device_kernel_headers, whose include dirs come from this variable.
# config.mk requires the path to end in "kernel-headers"; the directory itself
# is the include root.
LOCAL_KERNEL_HEADERS := $(DEVICE_PATH)/prebuilt/kernel-headers
TARGET_BOARD_KERNEL_HEADERS := $(LOCAL_KERNEL_HEADERS)

BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_IMAGE_NAME := Image
BOARD_KERNEL_PAGESIZE := 4096
BOARD_KERNEL_SEPARATED_DTBO := true

# dtb.img / dtbo.img come out of the kernel build (arch/arm64/boot/Makefile has
# both as targets) and are staged into prebuilt/ by 'scripts/build-all.sh
# kernel'. CipherOS deleted LineageOS' build/tasks/dt_image.mk, so nothing else
# produces them -- without these the boot/recovery image rules fail with
# "dtb.img ... missing and no known rule to make it".
ifneq ($(wildcard $(DEVICE_PATH)/prebuilt/dtbo.img),)
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/dtbo.img
endif
ifndef BOARD_PREBUILT_DTBOIMAGE
$(warning No prebuilt/dtbo.img -- run 'scripts/build-all.sh kernel' to stage the)
$(warning kernel artefacts; recovery.img will be built without a DTBO.)
endif
ifndef BOARD_PREBUILT_DTBIMAGE_DIR
ifeq ($(wildcard $(DEVICE_PATH)/prebuilt/dtb.img),)
$(warning No prebuilt/dtb.img -- run 'scripts/build-all.sh kernel' to stage the)
$(warning kernel artefacts; boot.img will be built without a dtb section and)
$(warning will very likely not boot on atoll.)
endif
endif

BOARD_BOOT_HEADER_VERSION := 2
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
BOARD_RAMDISK_USE_LZ4 := true

# Kernel source: Saamitk/Skynet, a 4.14.357-openela vendor kernel for this
# platform (see cipher.dependencies / local_manifests/miatoll.xml).
#
# CipherOS (AOSP based) does not ship the inline kernel build tasks that
# LineageOS carries in vendor/lineage, so builds on CipherOS need either
#   - TARGET_PREBUILT_KERNEL := <path to a prebuilt Image>, or
#   - the LineageOS kernel build glue synced/ported into build/make.
# Dropping an Image at $(DEVICE_PATH)/prebuilt/Image is picked up automatically.
# Build SKYNET with its own wrapper (`kernel/xiaomi/sm6250/scripts/build.sh`)
# and copy out/arch/arm64/boot/Image into prebuilt/, see README.md.
ifeq ($(TARGET_PREBUILT_KERNEL),)
ifneq ($(wildcard $(DEVICE_PATH)/prebuilt/Image),)
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/Image
endif
endif

ifeq ($(TARGET_PREBUILT_KERNEL),)
# Only used by LineageOS style inline kernel builds. SKYNET is normally built
# with scripts/build.sh (proton-clang), not with the AOSP prebuilt clang, so
# this is just the fallback toolchain for in-tree builds.
TARGET_KERNEL_ADDITIONAL_FLAGS += LD=ld.lld AR=llvm-ar NM=llvm-nm STRIP=llvm-strip OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump
TARGET_KERNEL_ARCH := arm64
TARGET_KERNEL_CLANG_COMPILE := true
TARGET_KERNEL_CLANG_VERSION ?= r563880c
TARGET_KERNEL_CONFIG := vendor/xiaomi/miatoll_defconfig
TARGET_KERNEL_NO_GCC := true
TARGET_KERNEL_SOURCE := kernel/xiaomi/sm6250
endif

BOARD_KERNEL_CMDLINE += androidboot.console=ttyMSM0
BOARD_KERNEL_CMDLINE += androidboot.hardware=qcom
BOARD_KERNEL_CMDLINE += androidboot.memcg=1
BOARD_KERNEL_CMDLINE += androidboot.usbcontroller=a600000.dwc3
BOARD_KERNEL_CMDLINE += cgroup.memory=nokmem,nosocket
BOARD_KERNEL_CMDLINE += console=ttyMSM0,115200n8
BOARD_KERNEL_CMDLINE += earlycon=msm_geni_serial,0xa88000
BOARD_KERNEL_CMDLINE += loop.max_part=7
BOARD_KERNEL_CMDLINE += lpm_levels.sleep_disabled=1
BOARD_KERNEL_CMDLINE += msm_rtb.enabled=1
BOARD_KERNEL_CMDLINE += msm_rtb.filter=0x237
BOARD_KERNEL_CMDLINE += service_locator.enable=1
BOARD_KERNEL_CMDLINE += swiotlb=1

# OTA assert
TARGET_OTA_ASSERT_DEVICE := curtana,excalibur,gram,joyeuse,miatoll

# Partitions
BOARD_BOOTIMAGE_PARTITION_SIZE := 134217728
BOARD_CACHEIMAGE_PARTITION_SIZE := 402653184
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 134217728
BOARD_SUPER_PARTITION_SIZE := 8589934592

BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_ext vendor product
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 8585740288

BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4

-include vendor/cipher/config/BoardConfigReservedSize.mk

TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product

BOARD_USES_METADATA_PARTITION := true

BOARD_FLASH_BLOCK_SIZE := 131072

# Platform
BOARD_USES_QCOM_HARDWARE := true
TARGET_BOARD_PLATFORM := atoll

# CipherOS picks up vendor/cipher/config/BoardConfigCipher.mk on its own (it is
# included from build/make/core/config.mk), which in turn pulls in
# vendor/cipher/config/BoardConfigQcom.mk + BoardConfigSoong.mk.
# Make the tree usable outside of CipherOS as well.
ifneq ($(CIPHER_BUILD),)
# CipherOS build, BoardConfigCipher.mk is already handled by build/make.
else ifneq ($(wildcard vendor/lineage/config/BoardConfigLineage.mk),)
include vendor/lineage/config/BoardConfigLineage.mk
endif

# Properties
TARGET_ODM_PROP += $(DEVICE_PATH)/odm.prop
TARGET_PRODUCT_PROP += $(DEVICE_PATH)/product.prop
TARGET_SYSTEM_PROP += $(DEVICE_PATH)/system.prop
TARGET_VENDOR_PROP += $(DEVICE_PATH)/vendor.prop

# Recovery
BOARD_INCLUDE_RECOVERY_DTBO := true
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/rootdir/etc/fstab.qcom
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true

# Releasetools
TARGET_RELEASETOOLS_EXTENSIONS := $(DEVICE_PATH)

# RIL
ENABLE_VENDOR_RIL_SERVICE := true

# Security patch level
VENDOR_SECURITY_PATCH := 2023-05-01

# Sepolicy
# CipherOS ships its own sepolicy split (device/cipher/sepolicy) while the
# LineageOS HALs used by this device expect device/lineage/sepolicy. Prefer the
# LineageOS tree (see cipher.dependencies / local_manifests/miatoll.xml) and
# fall back to the CipherOS one when it is not synced.
ifneq ($(wildcard device/lineage/sepolicy/libperfmgr/sepolicy.mk),)
include device/lineage/sepolicy/libperfmgr/sepolicy.mk
include device/lineage/sepolicy/libion/sepolicy.mk
else ifneq ($(wildcard device/cipher/sepolicy/common/sepolicy.mk),)
include device/cipher/sepolicy/common/sepolicy.mk
include device/cipher/sepolicy/qcom/sepolicy.mk
endif

# Vendor sepolicy is picked up through the linkfile created by
# hardware/qcom-caf/common (os_pickup_sepolicy_vndr.mk).
ifneq ($(wildcard device/qcom/sepolicy_vndr/SEPolicy.mk),)
include device/qcom/sepolicy_vndr/SEPolicy.mk
endif

# LineageOS hardware helpers used by this device:
#  * hardware/xiaomi  -- Xiaomi HALs (fingerprint, sensors multihal, touch)
#  * hardware/sony/timekeep -- keeps time across reboots, atoll's RTC is RO
ifneq ($(wildcard hardware/xiaomi/sepolicy/SEPolicy.mk),)
include hardware/xiaomi/sepolicy/SEPolicy.mk
endif
ifneq ($(wildcard hardware/sony/timekeep/sepolicy/SEPolicy.mk),)
include hardware/sony/timekeep/sepolicy/SEPolicy.mk
endif

BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor

# Updater
AB_OTA_UPDATER := false

# Verified Boot
BOARD_AVB_ENABLE := true
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3
BOARD_AVB_RECOVERY_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_RECOVERY_ALGORITHM := SHA256_RSA4096
BOARD_AVB_RECOVERY_ROLLBACK_INDEX := 1
BOARD_AVB_RECOVERY_ROLLBACK_INDEX_LOCATION := 1
BOARD_AVB_VBMETA_SYSTEM := system system_ext product
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA4096
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := 1
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 1

# WiFi
BOARD_WLAN_DEVICE := qcwcn
BOARD_HOSTAPD_DRIVER := NL80211
BOARD_HOSTAPD_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
BOARD_WPA_SUPPLICANT_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)
QC_WIFI_HIDL_FEATURE_DUAL_AP := true
WIFI_DRIVER_DEFAULT := qca_cld3
WIFI_DRIVER_STATE_CTRL_PARAM := "/dev/wlan"
WIFI_DRIVER_STATE_OFF := "OFF"
WIFI_DRIVER_STATE_ON := "ON"
WIFI_HIDL_FEATURE_AWARE := true
WIFI_HIDL_FEATURE_DUAL_INTERFACE := true
WIFI_HIDL_UNIFIED_SUPPLICANT_SERVICE_RC_ENTRY := true
WPA_SUPPLICANT_VERSION := VER_0_8_X

# Inherit proprietary blobs
include vendor/xiaomi/miatoll/BoardConfigVendor.mk

# Miui-Camera
-include device/xiaomi/miuicamera-miatoll/BoardConfig.mk

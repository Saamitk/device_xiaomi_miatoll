#
# SPDX-FileCopyrightText: The LineageOS Project
# SPDX-FileCopyrightText: 2025 The CipherOS Project
# SPDX-License-Identifier: Apache-2.0
#

#
# Device flags -- these HAVE to be set before the inherits below.
# vendor/cipher/config/common.mk bakes them into
# PRODUCT_SYSTEM_DEFAULT_PROPERTIES at inherit time (ro.cipher.maintainer,
# ro.cipher.battery.capacity, ro.cipher.screen.size, ...) and
# vendor/cipher/config/bootanimation.mk picks the bootanimation from
# TARGET_BOOT_ANIMATION_RES. Setting them after the inherit silently produces
# empty props and the generic boot animation.
#

# Face unlock (ParanoidSense)
TARGET_FACE_UNLOCK_SUPPORTED := true

# Background blur
CIPHER_BLUR := true

# Material Expressive UI
CIPHER_EXPRESSIVE := true

# Maintainer name shown in Settings
CIPHER_MAINTAINER := Saamitk

# Device info shown in Settings > About device
CIPHER_BATTERY := 5020
CIPHER_SCREEN := 6.67

# Build status. Set to true only for official CipherOS builds.
CIPHER_OFFICIAL := false

# Vanilla by default. Build GApps images with CIPHER_GAPPS=true.
CIPHER_GAPPS ?= false

# Build type
CIPHER_TEST := false

# Screen / boot animation
TARGET_BOOT_ANIMATION_RES := 1080
TARGET_SCREEN_HEIGHT := 2400
TARGET_SCREEN_WIDTH := 1080

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
TARGET_SUPPORTS_OMX_SERVICE := false
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/non_ab_device.mk)

# Inherit from miatoll device
$(call inherit-product, device/xiaomi/miatoll/device.mk)

# Inherit common CipherOS stuff.
$(call inherit-product, vendor/cipher/config/common_full_phone.mk)

PRODUCT_NAME := cipher_miatoll
PRODUCT_DEVICE := miatoll
PRODUCT_MANUFACTURER := Xiaomi
PRODUCT_BRAND := Redmi
PRODUCT_MODEL := SM6250

PRODUCT_GMS_CLIENTID_BASE := android-xiaomi

# Build info (taken from the last MIUI 14 release for miatoll)
BUILD_FINGERPRINT := Redmi/miatoll_global/miatoll:12/RKQ1.211019.001/V14.0.3.0.SJZMIXM:user/release-keys

PRODUCT_BUILD_PROP_OVERRIDES += \
    TARGET_DEVICE=miatoll \
    PRODUCT_NAME=miatoll_global \
    PRIVATE_BUILD_DESC="miatoll_global-user 12 SKQ1.211019.001 V14.0.3.0.SJZMIXM release-keys"

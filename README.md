# Device tree for miatoll devices

<p align="center">
  <img src="https://fdn2.gsmarena.com/vv/pics/xiaomi/xiaomi-redmi-note-9-pro-global-1.jpg" width="320" alt="Xiaomi Miatoll">
</p>

<p align="center">
  Redmi Note 9 Pro / Note 9S / Note 9 Pro Max / POCO M2 Pro
</p>

---

## Codename
`miatoll`

## Supported Devices
- Redmi Note 9 Pro (`curtana`)
- Redmi Note 9 Pro Max (`excalibur`)
- Redmi Note 9S (`gram`)
- POCO M2 Pro (`joyeuse`)

---

## Specifications

| Component | Details |
|-----------|---------|
| SoC | Qualcomm Snapdragon 720G (SM6250 / SM7125) |
| CPU | Octa-core Kryo 465 |
| GPU | Adreno 618 |
| Display | 6.67" FHD+ IPS LCD |
| Resolution | 2400 x 1080 |
| Battery | 5020 mAh |
| Charging | 30W Fast Charging |

---

## CipherOS

This tree is set up for **CipherOS 8.x (Android 17, `cp4a`)**. The product is
`cipher_miatoll`.

### 1. Sync CipherOS

```bash
repo init -u https://github.com/CipherOS/android_manifest.git -b seventeen
```

Before the first sync, install the device local manifest. CipherOS' manifest is
plain AOSP + CipherOS forks: it carries neither the Qualcomm CAF hardware from
LineageOS nor a `github` remote, both of which this device needs. The snippet in
[`local_manifests/miatoll.xml`](local_manifests/miatoll.xml) provides them,
including the `hardware/qcom-caf/common` linkfiles (`device/qcom/sepolicy_vndr/SEPolicy.mk`
and `hardware/qcom-caf/sm8150/Android.bp`) that `repo` cannot create from
`cipher.dependencies` alone.

```bash
cp local_manifests/miatoll.xml .repo/local_manifests/00-miatoll.xml
repo sync -c --force-sync --optimized-fetch --no-tags \
          --no-clone-bundle --prune -j$(nproc --all)
```

`cipher.dependencies` is picked up by `vendor/cipher/build/tools/roomservice.py`
(`breakfast miatoll`) and covers the miatoll-only repositories:

| Path | Repository | Branch |
|------|------------|--------|
| `vendor/xiaomi/miatoll` | [`Saamitk/android_vendor_xiaomi_miatoll`](https://github.com/Saamitk/android_vendor_xiaomi_miatoll) | `17` (`17-clo`, `17-shinkai` also exist) |
| `kernel/xiaomi/sm6250` | [`Saamitk/Skynet`](https://github.com/Saamitk/Skynet) | `main` |
| `hardware/xiaomi` | `arshad-jamil33/android_hardware_xiaomi` | `17` |
| `device/xiaomi/miuicamera-miatoll` | `arshad-jamil33/android_device_xiaomi_miuicamera-miatoll` | `17` |
| `vendor/xiaomi/miuicamera-miatoll` | `arshad-jamil33/android_vendor_xiaomi_miuicamera-miatoll` | `17` |

> If your synced CipherOS manifest already provides one of the repositories in
> `local_manifests/miatoll.xml` (for example when CipherOS adds the LineageOS
> snippet at a later point), delete the matching `<project>` line to avoid a
> duplicate-path error.

### 2. Build

```bash
. build/envsetup.sh
lunch cipher_miatoll-cp4a-userdebug
m bacon -j$(nproc --all)
```

Other available lunch targets: `cipher_miatoll-cp4a-user`,
`cipher_miatoll-cp4a-eng`.

### Kernel (SKYNET)

`kernel/xiaomi/sm6250` is [SKYNET](https://github.com/Saamitk/Skynet)
(4.14.357-openela, BakaSU/SUSFS, `main` branch). The defconfig this tree uses,
`vendor/xiaomi/miatoll_defconfig`, is exactly the one SKYNET ships.

SKYNET has its own build wrapper, which is the supported way to build it:

```bash
cd kernel/xiaomi/sm6250

# same toolchain family as the SKYNET CI
git clone --depth 1 https://github.com/kdrag0n/proton-clang.git "$HOME/clang"

# plain Image for the ROM build
./scripts/build.sh --clang-dir "$HOME/clang/bin" --jobs "$(nproc --all)" \
                   --no-polly --target Image

mkdir -p ../../../device/xiaomi/miatoll/prebuilt
cp out/arch/arm64/boot/Image ../../../device/xiaomi/miatoll/prebuilt/Image
```

`prebuilt/Image` is picked up automatically by `BoardConfig.mk` as
`TARGET_PREBUILT_KERNEL` (see [`prebuilt/README.md`](prebuilt/README.md); the
file itself is git-ignored). Without it `m bacon` has no kernel to package into
`boot.img`, because CipherOS' `build/make` has no inline kernel build step.

Alternatively, update the kernel on an installed ROM with SKYNET's AnyKernel3
ZIP (GitHub Actions artifact / release):

```bash
adb reboot sideload
adb sideload skynet-17R-XXXX.zip   # kernel only, keeps the ROM
```

### 3. CipherOS flags

All flags live in [`cipher_miatoll.mk`](cipher_miatoll.mk):

| Flag | Value | Note |
|------|-------|------|
| `TARGET_FACE_UNLOCK_SUPPORTED` | `true` | ParanoidSense face unlock |
| `CIPHER_BLUR` | `true` | Background blur |
| `CIPHER_MAINTAINER` | `KimChi` | Maintainer shown in Settings |
| `CIPHER_BATTERY` / `CIPHER_SCREEN` | `5020` / `6.67` | Shown in Settings > About device |
| `CIPHER_OFFICIAL` | `false` | Flip to `true` for official builds |
| `CIPHER_GAPPS` | `false` | Build with GApps via `CIPHER_GAPPS=true` |

`TARGET_BOOT_ANIMATION_RES := 1080` is set as well, so the CipherOS boot
animation is picked at the correct resolution.

### What changed compared to the LineageOS/MistOS tree

* Dependencies point at your own trees:
  `Saamitk/android_vendor_xiaomi_miatoll` (`17`) for blobs and
  `Saamitk/Skynet` (`main`) as `kernel/xiaomi/sm6250`.
* `lineage_miatoll.mk` -> `cipher_miatoll.mk`, inheriting
  `vendor/cipher/config/common_full_phone.mk`; `PRODUCT_NAME := cipher_miatoll`
  and `COMMON_LUNCH_CHOICES` use the `cp4a` release config.
* Build-fingerprint override moved to the standard AOSP form
  (`BUILD_FINGERPRINT` + `PRIVATE_BUILD_DESC`) instead of LineageOS'
  `BuildFingerprint`/`BuildDesc` keys.
* `-include vendor/cipher/config/BoardConfigReservedSize.mk` (honours
  `CIPHER_GAPPS`) replaces the `vendor/lineage` reserved-size include.
  `vendor/cipher/config/BoardConfigCipher.mk` is picked up automatically by
  CipherOS' `build/make`, so it is *not* included again here.
* `TARGET_INIT_VENDOR_LIB` is exported for the device `libinit` — that is how
  CipherOS wires custom init libraries
  (`vendor/cipher/config/BoardConfigSoong.mk` -> `lineageGlobalVars:target_init_vendor_lib`).
  The `libinit` Soong config is kept for LineageOS-based builds.
* The FM app is packaged as `FMRadio` (+ its privapp whitelist) instead of the
  old `FM2` module name.
* MistOS-only properties (`ro.mist.*`) and flags (`MISTOS_MAINTAINER`,
  `MIST_BUILD_TYPE`, `WITH_GMS`, `BYPASS_CHARGE_SUPPORTED`, ...) were dropped.
* `hardware/dolby`, `Aperture` and `LineageSDK` overlays, and the FM app are now
  optional (`inherit-product-if-exists` / repo-presence checks) so the tree does
  not hard-fail on a ROM that does not ship them.
* The QTI thermal HAL and WLAN Soong namespaces are added explicitly: CipherOS'
  `vendor/cipher/config/BoardConfigQcom.mk` is older than LineageOS' copy and
  does not add them. `hardware/qcom-caf/thermal-legacy-um` and
  `vendor/qcom/opensource/healthd-ext` (QTI health HAL) are in the local
  manifest for the same reason.
* A duplicated `android.hardware.thermal-service.qti` entry (from the old
  "TimeKeep" block) was removed.

### ROM side requirements (porting notes)

These are *not* device-tree issues, but they are required for a booting CipherOS
build of miatoll. Check them when you update/port:

1. **Kernel build integration.** CipherOS' `build/make` fork (AOSP 17) does not
   ship the inline kernel build tasks LineageOS has in `vendor/lineage`; there is
   no `TARGET_KERNEL_SOURCE` build step. Either
   * build SKYNET separately (`kernel/xiaomi/sm6250/scripts/build.sh`) and drop
     `Image` into `device/xiaomi/miatoll/prebuilt/` — picked up automatically — or
     set `TARGET_PREBUILT_KERNEL := <path to Image>`; the tree then skips the
     in-tree kernel variables (see "Kernel (SKYNET)" above), or
   * add the LineageOS kernel build glue (`vendor/lineage/config/BoardConfigKernel.mk`
     + `build/tasks/kernel.mk` and the `build/make` hooks) to your CipherOS tree;
     the in-tree variables then use the SKYNET source at `kernel/xiaomi/sm6250`.

   Note: SKYNET keeps its atoll DTS in `arch/arm64/boot/dts/qcom`, while CAF
   4.14 trees (and LineageOS' dtb/dtbo build targets) expect
   `arch/arm64/boot/dts/vendor/qcom`. If you go the inline-kernel route, point
   `TARGET_KERNEL_DTB`/dtbo targets at the SKYNET path, or build the kernel
   standalone and use `prebuilt/Image` + SKYNET's AnyKernel3 ZIP.
2. **Camera hooks.** `camera,override_format_from_reserved` and
   `libcameraservice,ext_lib` are LineageOS patches to `frameworks/av`. An
   unpatched AOSP `frameworks/av` ignores them: the aux-camera extension
   (`camera/CameraProviderExtension.cpp`) is not built and the legacy reserved
   format override is not applied (preview/still-capture regressions on atoll).
   Cherry-pick the LineageOS camera patches, or drop those two lines in
   `device.mk` if you do not care about the aux camera.
3. **`libinit`.** On CipherOS the vendor init library is linked through
   `TARGET_INIT_VENDOR_LIB`; this requires CipherOS' `vendor_init` Soong module
   (`vendor/cipher/build/soong/Android.bp`) to be present. On a plain AOSP tree
   the `libinit` Soong config from LineageOS' `system/core` patch is used.
4. **Sepolicy.** `device/lineage/sepolicy` (libperfmgr/libion rules) and
   `device/qcom/sepolicy_vndr` (legacy-um) are required; `BoardConfig.mk`
   includes both defensively and falls back to `device/cipher/sepolicy` if the
   LineageOS tree is not synced.
5. **Legacy ION.** `libion,legacy_impl` is a LineageOS hook; AOSP's `libion`
   ignores it. Keep the vendor blobs' ION handling in mind if graphics/HALs
   misbehave on this 4.14 kernel.
6. **`extract-files.py`** uses LineageOS `tools/extract-utils`
   (`prebuilts/extract-tools`). Only needed when regenerating `proprietary-files.txt`,
   not for building.

---

## Credits

- The LineageOS Project
- The CipherOS Project
- [arshad-jamil33](https://github.com/arshad-jamil33) for the miatoll vendor/kernel/hardware repos
- All miatoll maintainers and contributors

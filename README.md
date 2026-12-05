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
repo sync -c -j4 --force-sync --optimized-fetch --no-tags \
          --no-clone-bundle --prune
```

`cipher.dependencies` is picked up by `vendor/cipher/build/tools/roomservice.py`
(`breakfast miatoll`) and covers the miatoll-only repositories:

| Path | Repository | Branch |
|------|------------|--------|
| `vendor/xiaomi/miatoll` | [`Saamitk/android_vendor_xiaomi_miatoll`](https://github.com/Saamitk/android_vendor_xiaomi_miatoll) | `17` (`17-clo`, `17-shinkai` also exist) |
| `kernel/xiaomi/sm6250` | [`Saamitk/Skynet`](https://github.com/Saamitk/Skynet) | `main` |
| `hardware/xiaomi` | [`LineageOS/android_hardware_xiaomi`](https://github.com/LineageOS/android_hardware_xiaomi) | `lineage-24.0` |
| `hardware/sony/timekeep` | [`LineageOS/android_hardware_sony_timekeep`](https://github.com/LineageOS/android_hardware_sony_timekeep) | `lineage-24.0` |
| `device/xiaomi/miuicamera-miatoll` | [`Saamitk/android_device_xiaomi_miuicamera-miatoll`](https://github.com/Saamitk/android_device_xiaomi_miuicamera-miatoll) | `17` |
| `vendor/xiaomi/miuicamera-miatoll` | [`Saamitk/android_vendor_xiaomi_miuicamera-miatoll`](https://github.com/Saamitk/android_vendor_xiaomi_miuicamera-miatoll) | `17` |
| `vendor/dolby` | [`AndroidOne-Experience/vendor_dolby`](https://github.com/AndroidOne-Experience/vendor_dolby) | `v1.3` (`v1.2`, `v1.1_atmos`, `v1.1-motorola` also exist) |

> If your synced CipherOS manifest already provides one of the repositories in
> `local_manifests/miatoll.xml` (for example when CipherOS adds the LineageOS
> snippet at a later point), delete the matching `<project>` line to avoid a
> duplicate-path error.

### 2. Build

```bash
. build/envsetup.sh
lunch cipher_miatoll-cp4a-user
m bacon -j$(nproc --all)
```

This is a **vanilla, `-user`** build: `CIPHER_GAPPS := false` and
`CIPHER_MAINTAINER := Saamitk` in `cipher_miatoll.mk`. Lunch targets:
`cipher_miatoll-cp4a-user` (release), `cipher_miatoll-cp4a-userdebug` and
`cipher_miatoll-cp4a-eng` (debugging).

### Kernel (SKYNET)

`kernel/xiaomi/sm6250` is [SKYNET](https://github.com/Saamitk/Skynet)
(4.14.357-openela, BakaSU/SUSFS, `main` branch). The defconfig this tree uses,
`vendor/xiaomi/miatoll_defconfig`, is exactly the one SKYNET ships.

SKYNET carries BakaSU (a KernelSU fork) + SUSFS in-tree. **This ROM is built
rootless**: the kernel is compiled with `--no-ksu`, which SKYNET packages as its
`17S` flavour (no `CONFIG_KSU`, no `CONFIG_KSU_SUSFS`, no root manager, no
`persist.sys` root props). Use `NO_KSU=0` if you ever want the rooted `17R`
kernel instead.

SKYNET has its own build wrapper, which is the supported way to build it:

```bash
cd kernel/xiaomi/sm6250

# same toolchain family as the SKYNET CI
git clone --depth 1 https://github.com/kdrag0n/proton-clang.git "$HOME/clang"

# plain Image for the ROM build, no BakaSU/SUSFS
./scripts/build.sh --clang-dir "$HOME/clang/bin" --jobs "$(nproc --all)" \
                   --no-polly --no-ksu --target Image

mkdir -p ../../../device/xiaomi/miatoll/prebuilt
cp out/arch/arm64/boot/Image ../../../device/xiaomi/miatoll/prebuilt/Image
```

The `kernel` stage also runs `make headers_install` and copies the UAPI headers
into `prebuilt/kernel-headers/` (the directory itself is the include root, and
`config.mk` insists the path ends in `kernel-headers`), which
`TARGET_BOARD_KERNEL_HEADERS` points at — the CAF audio/display/ipa HALs compile against them.

`prebuilt/Image` is picked up automatically by `BoardConfig.mk` as
`TARGET_PREBUILT_KERNEL` (see [`prebuilt/README.md`](prebuilt/README.md); the
file itself is git-ignored). Without it `m bacon` has no kernel to package into
`boot.img`, because CipherOS' `build/make` has no inline kernel build step.

Alternatively, update the kernel on an installed ROM with SKYNET's AnyKernel3
ZIP (GitHub Actions artifact / release):

```bash
adb reboot sideload
adb sideload skynet-17S-XXXX.zip   # rootless kernel only, keeps the ROM
```

### 3. MIUI camera

LineageOS' MIUI camera port, from your two repos: the device tree
(`device/xiaomi/miuicamera-miatoll`) and the prebuilt blob tree
(`vendor/xiaomi/miuicamera-miatoll`), both on branch `17`.

The device tree already picks them up, so nothing else is needed:

* `device.mk` inherits `device/xiaomi/miuicamera-miatoll/device.mk` (which in
  turn inherits `vendor/xiaomi/miuicamera-miatoll/miuicamera-miatoll-vendor.mk`).
* `BoardConfig.mk` ends with `-include device/xiaomi/miuicamera-miatoll/BoardConfig.mk`,
  which wires `TARGET_SYSTEM_PROP`, the system-ext private sepolicy and the
  vendor sepolicy of the camera tree.

That packages `MiuiCamera` + `MiuiExtraPhoto`, the ArcSoft gallery libs, the
Arm64 JNI libs (`libcamera_*_jni.xiaomi`), the privapp/hidden-API allowlists and
`libgui_shim_miuicamera`. Aperture is still built as well — if you want the MIUI
camera to be the only one, delete the `ApertureMiatoll` block in `device.mk`
(and optionally `overlay/packages/apps/Aperture`).

### 4. Dolby Atmos

`vendor/dolby` (branch `v1.3`) provides Dolby Atmos/DAX (`DolbyDaxUI`,
`persist.vendor.audio_fx.current=dolby`), the DMS/DAP HIDL services and
firmware, the Dolby volume leveller (`dvl`) effects, and the Dolby Audio codecs
(AC3 / EAC3 / EAC3-JOC / AC4).

* `device.mk` inherits `vendor/dolby/dolby-setup.mk`, which pulls in the
  prebuilts, HIDL manifests, sepolicy, DAX config and the Dolby codec XML.
* `audio/audio_effects.xml` is already carrying the Dolby `dap`, `dvl`,
  `gamedap` and `vqe` libraries/effects (the file is installed verbatim into
  `vendor/etc/`), so the DAX UI has working effect hooks.
* Dolby Vision stays disabled (`TARGET_SUPPORTS_DOVI` unset): the miatoll panels
  are not DoVi certified.

The only piece the device tree cannot own is the codec list: the top-level
`vendor/etc/media_codecs.xml` ships inside
`hardware/qcom-caf/sm8150/media` (`conf_files/atoll/media_codecs.xml`). Add one
line to it so the Dolby codecs get registered:

```bash
TREE=~/cipher bash ~/cipher/device/xiaomi/miatoll/scripts/build-all.sh patch
```

(the `patch` stage does this sed, plus the `mkdir` cleanup described in the
porting table below)

`vendor/dolby/dolby-setup.mk` installs its `media_codecs_dolby.xml`, which is
itself just `<Include href="media_codecs_dolby_audio.xml"/>` +
`<Include href="media_codecs_dolby_vision.xml"/>`. Skip the patch and the DAX
effects still work — you only lose playback of AC3/EAC3/AC4 files.

### 5. CipherOS flags

All flags live at the **top** of [`cipher_miatoll.mk`](cipher_miatoll.mk). They
must be set *before* `inherit-product vendor/cipher/config/common_full_phone.mk`:
CipherOS' `config/common.mk` bakes `CIPHER_MAINTAINER`, `CIPHER_BATTERY`,
`CIPHER_SCREEN` straight into `ro.cipher.*` at inherit time and
`config/bootanimation.mk` reads `TARGET_BOOT_ANIMATION_RES` the same way —
setting them afterwards silently gives you empty props and the generic boot
animation.

| Flag | Value | Note |
|------|-------|------|
| `TARGET_FACE_UNLOCK_SUPPORTED` | `true` | ParanoidSense face unlock |
| `CIPHER_BLUR` | `true` | Background blur |
| `CIPHER_MAINTAINER` | `Saamitk` | Maintainer shown in Settings |
| `CIPHER_BATTERY` / `CIPHER_SCREEN` | `5020` / `6.67` | Shown in Settings > About device |
| `CIPHER_OFFICIAL` | `false` | Flip to `true` for official builds |
| `CIPHER_GAPPS` | `false` | Vanilla (no GApps); build GApps with `CIPHER_GAPPS=true` |

`TARGET_BOOT_ANIMATION_RES := 1080` is set as well, so the CipherOS boot
animation is picked at the correct resolution.

### 6. Full build walkthrough (start to end)

Everything is wrapped in [`scripts/build-all.sh`](scripts/build-all.sh), so the
short version is:

```bash
TREE=~/cipher bash scripts/build-all.sh prep     # repo init + sync
TREE=~/cipher bash scripts/build-all.sh kernel   # SKYNET -> prebuilt/Image
TREE=~/cipher bash scripts/build-all.sh patch    # Dolby codecs (optional)
TREE=~/cipher bash scripts/build-all.sh build    # lunch + m bacon
# or all four at once:  TREE=~/cipher bash scripts/build-all.sh all
```

Every stage is resumable and safe to re-run. The manual equivalent follows.
`$TREE` is your source root, `~/bin` is where the kernel toolchain goes.

**0. Host packages** (Ubuntu 22.04/24.04, ≥ 400 GB disk, ≥ 16 GB RAM + swap):

```bash
sudo apt update && sudo apt install -y \
  bc bison build-essential ccache curl flex g++-multilib gcc-multilib git \
  git-lfs gnupg gperf imagemagick lib32readline-dev lib32z1-dev libelf-dev \
  liblz4-tool libsdl1.2-dev libssl-dev libxml2 libxml2-utils lzop pngcrush \
  python3 rsync schedtool squashfs-tools xsltproc zip zlib1g-dev openjdk-21-jdk
git lfs install
```

**1. `repo`**

```bash
mkdir -p ~/bin && export PATH=~/bin:$PATH
curl https://storage.googleapis.com/git-repo-downloads/repo > ~/bin/repo
chmod a+x ~/bin/repo
git config --global user.name  "Your Name"
git config --global user.email "you@example.com"
```

**2. CipherOS manifest + device tree**

```bash
export TREE=~/cipher
mkdir -p "$TREE" && cd "$TREE"

repo init -u https://github.com/CipherOS/android_manifest.git -b seventeen --git-lfs
git clone https://github.com/Saamitk/device_xiaomi_miatoll.git -b 17 device/xiaomi/miatoll
```

**3. Local manifest (CAF hardware, LineageOS sepolicy, kernel paths)**

```bash
mkdir -p .repo/local_manifests
cp device/xiaomi/miatoll/local_manifests/miatoll.xml .repo/local_manifests/00-miatoll.xml
```

**4. Sync** (1–4 hours on a normal connection; keep `-j4` — GitHub rate-limits
aggressive syncs and starts answering `429`/`403` to `repo`)

```bash
repo sync -c -j4 --force-sync --no-clone-bundle --no-tags --prune
```

The device tree, `vendor/xiaomi/miatoll`, `kernel/xiaomi/sm6250`,
`device/xiaomi/miuicamera-miatoll`, `vendor/xiaomi/miuicamera-miatoll` and
`vendor/dolby` come from the local manifest / `cipher.dependencies`, *not* from
the CipherOS manifest — check them with `ls vendor/dolby` etc. before building.

**5. Kernel (SKYNET)** — must happen before `m bacon`:

```bash
mkdir -p ~/bin/clang && cd "$TREE"
git clone --depth 1 https://github.com/kdrag0n/proton-clang.git ~/bin/clang
cd kernel/xiaomi/sm6250
./scripts/build.sh --clang-dir ~/bin/clang/bin --jobs $(nproc --all) \
                   --no-polly --no-ksu --target Image
cp out/arch/arm64/boot/Image "$TREE"/device/xiaomi/miatoll/prebuilt/Image
```

**6. Vendor-side patches** (all applied by the `patch` stage, idempotent):

```bash
cd "$TREE"
# Dolby codecs -> media_codecs.xml (see 4. Dolby Atmos)
sed -i 's|<MediaCodecs>|<MediaCodecs>\n    <Include href="media_codecs_dolby.xml" />|' \
    hardware/qcom-caf/sm8150/media/conf_files/atoll/media_codecs.xml
# drop the LineageOS-only "mkdir" Soong modules (CipherOS has no such type)
TREE="$TREE" bash device/xiaomi/miatoll/scripts/build-all.sh patch
```

**7. ccache** (optional but strongly recommended — halves rebuild time)

```bash
export USE_CCACHE=1
export CCACHE_EXEC=$(command -v ccache)
export CCACHE_DIR=~/.ccache
ccache -M 50G -F 0
```

**8. Build**

```bash
cd "$TREE"
. build/envsetup.sh
lunch cipher_miatoll-cp4a-user
m bacon -j$(nproc --all)
```

Output: `out/target/product/miatoll/CipherOS-*-miatoll-*.zip`
(`boot.img`, `recovery.img`, `dtbo.img`, `super_empty.img` sit next to it).

Build flavours:

```bash
CIPHER_GAPPS=true  m bacon -j$(nproc --all)   # with GApps
CIPHER_OFFICIAL=true CIPHER_GAPPS=false m bacon -j$(nproc --all)  # maintainer build
```

**9. Flash** (miatoll is A-only / non-A-B, needs a recovery)

```bash
adb reboot bootloader
fastboot flash recovery out/target/product/miatoll/recovery.img
fastboot reboot recovery          # or: fastboot boot out/target/product/miatoll/recovery.img
# in recovery: Factory reset -> Format data/factory reset (first install only)
adb sideload out/target/product/miatoll/CipherOS-*-miatoll-*.zip
```

For a dirty upgrade from an older CipherOS/LineageOS build just `adb sideload`
the zip from recovery; `-w`/format data is only needed when the data layout or
the signing keys changed.

### What changed compared to the LineageOS/MistOS tree

All the trees that were supplied (vendor blobs, kernel, MIUI camera, hardware
HALs) are **LineageOS-shaped**: they inherit `vendor/lineage`, expect
LineageOS' sepolicy split, LineageOS' inline kernel build (`TARGET_KERNEL_SOURCE`
handled by `build/tasks/kernel.mk`) and LineageOS' Soong config namespaces.
CipherOS is AOSP + `vendor/cipher`: different product inherit, different
sepolicy tree, and no kernel build task at all. So the port work was:

| LineageOS thing | What CipherOS needs |
|---|---|
| `inherit-product vendor/lineage/config/common_full_phone.mk` | `vendor/cipher/config/common_full_phone.mk` |
| `vendor/lineage/config/BoardConfigKernel.mk` + `build/tasks/kernel.mk` | nothing to inherit — the kernel is built out-of-tree and dropped into `prebuilt/Image` |
| `device/lineage/sepolicy` | `device/cipher/sepolicy` fallback (kept both, preference is detected) |
| reserved-size include from `vendor/lineage` | `vendor/cipher/config/BoardConfigReservedSize.mk` |
| LineageSDK / Aperture / FM as hard dependencies | optional, guarded by repo presence |
| `BuildFingerprint`/`BuildDesc` keys | AOSP `BUILD_FINGERPRINT` + `PRIVATE_BUILD_DESC` |
| Cipher flags don't exist at all | `CIPHER_*` flags wired in `cipher_miatoll.mk` |
| `mkdir` Soong module (`hardware/qcom-caf/common`, Lineage plugin) | type doesn't exist on CipherOS → modules stripped by `scripts/build-all.sh patch`, mount points created with placeholder files |
| `select()` inside `export_cflags` (CAF display repos) | soong refuses it (non-configurable property) → `patch` stage rewrites it to `[]`, same as the `default:` branch (no `SOONG_CONFIG_qtidisplay` is set) |
| `generated_kernel_header_defaults` / kernel uapi headers (Lineage's `vendor/lineage/build/soong`) | CipherOS has no such defaults, so the script publishes `vendor/miatoll-kernel-headers/Android.bp` (root namespace) exporting `include/`; the `kernel` stage fills it via `make headers_install`. CipherOS' `cc/cc.go` also rewrites `generated_kernel_headers`/`qti_kernel_headers` to the vendor-only `device_kernel_headers`, so `patch` flips that module to `vendor_available: true` — platform modules like `libudfps_extension.xiaomi` need a platform variant |
| `org.lineageos.settings.resources` in `hardware/xiaomi/packages/EsimSwitcher` | CipherOS carries no LineageOS resource repos, and soong fails analysis on the undefined dep even though nothing installs the app → `patch` drops that one `static_libs` entry |

Everything else (HALs, blobs, overlays, sepolicy rules, the camera hooks in
`frameworks/av`) is used as-is from the LineageOS-side trees.


* Dependencies point at your own trees:
  `Saamitk/android_vendor_xiaomi_miatoll` (`17`) for blobs,
  `Saamitk/Skynet` (`main`) as `kernel/xiaomi/sm6250`, the two
  `Saamitk` MIUI-camera trees (`17`) and `AndroidOne-Experience/vendor_dolby`
  (`v1.3`) as `vendor/dolby`.
* Dolby is wired to `vendor/dolby/dolby-setup.mk` instead of the old
  `hardware/dolby/dolby.mk`; `audio/audio_effects.xml` now also carries the
  `dvl` library and the `dlb_*_listener` effects the DAX UI needs.
* The kernel is built rootless (`--no-ksu`): no BakaSU/KernelSU, no SUSFS.
* `hardware/xiaomi` is the upstream LineageOS tree again (`lineage-24.0`), not the
  fork — it provides the fingerprint AIDL service
  (`android.hardware.biometrics.fingerprint-service.xiaomi`) and the sensors
  multihal this device already lists.
* `hardware/sony/timekeep` is wired in (`TimeKeep` app + `timekeep` binary +
  its sepolicy) because atoll's RTC is read-only; without it the clock drifts
  backwards after every reboot.
* MIUI camera is a first-class part of the build (`device.mk` + `BoardConfig.mk`
  of `device/xiaomi/miuicamera-miatoll`) instead of a dangling
  `inherit-product-if-exists`.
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
* `Aperture`, `LineageSDK` overlays and the FM app are now
  optional (`inherit-product-if-exists` / repo-presence checks) so the tree does
  not hard-fail on a ROM that does not ship them.
* The QTI thermal HAL and WLAN Soong namespaces are added explicitly: CipherOS'
  `vendor/cipher/config/BoardConfigQcom.mk` is older than LineageOS' copy and
  does not add them. `hardware/qcom-caf/thermal-legacy-um` and
  `vendor/qcom/opensource/healthd-ext` (QTI health HAL) are in the local
  manifest for the same reason.
* A duplicated `android.hardware.thermal-service.qti` entry (from the old
  "TimeKeep" block) was removed.

### Alignment with vendor/cipher

Checked against `CipherOS/android_vendor_cipher@seventeen` and
`CipherOS/android_build@seventeen`; this tree follows their conventions rather
than working around them.

- **Product makefile** mirrors `vendor/cipher/product/cipher_sampledevice.mk`:
  `core_64_bit.mk` -> `full_base_telephony.mk` -> `device.mk` ->
  `vendor/cipher/config/common_full_phone.mk`, with every `CIPHER_*` /
  `TARGET_BOOT_ANIMATION_RES` flag set *before* the inherit, because
  `vendor/cipher/config/common.mk` bakes them into
  `PRODUCT_SYSTEM_DEFAULT_PROPERTIES` at inherit time.
- **BoardConfigCipher.mk comes for free.** `build/make/core/config.mk` includes
  `vendor/cipher/config/BoardConfigCipher.mk` when `CIPHER_BUILD` is set, and
  that variable is assigned by `vendor/cipher/config/common.mk` during product
  config -- which runs first, because `config.mk` includes `envsetup.mk`
  (product config, board config) before that point. `BoardConfigCipher.mk` then
  pulls in `BoardConfigQcom.mk` (`BOARD_USES_QCOM_HARDWARE`) and
  `BoardConfigSoong.mk` (the `lineageGlobalVars` / `lineageQcomVars` Soong
  config vars, including `target_init_vendor_lib`, which is why `device.mk` can
  export `TARGET_INIT_VENDOR_LIB`). The device BoardConfig keeps a fallback to
  `vendor/lineage/config/BoardConfigLineage.mk` so the tree also builds outside
  CipherOS.
- **`m bacon` is the right target**: `vendor/cipher/build/tasks/bacon.mk` defines
  the `bacon` goal, which wraps `INTERNAL_OTA_PACKAGE_TARGET` and runs
  `vendor/cipher/build/tools/cipher.sh`.
- **RBE is injected by `build/make/core/rbe.mk`**, which appends rewrapper to
  `CC_WRAPPER` / `CXX_WRAPPER` and is gated on `USE_REWRAPPER`. Both
  `USE_RBE` and `USE_REWRAPPER` are pinned to false in `BoardConfig.mk`; the
  separate soong-side `remote_*` rule bindings are handled in
  `scripts/build-all.sh` (or standalone via
  `scripts/fix-soong-remote-bindings.sh`).
- **Prebuilt kernel only.** `vendor/cipher` commit
  [310a83a5](https://github.com/CipherOS/android_vendor_cipher/commit/310a83a518b490a057e385831975356493b970e4)
  ("cipher: build: Drop inline kernel-build system") deleted
  `build/tasks/kernel.mk`, `dt_image.mk`, `generator/` and the original
  `BoardConfigSoong.mk`, so CipherOS has no `m kernel` and maintainers ship a
  prebuilt kernel. Note that `TARGET_PREBUILT_KERNEL` is *not* referenced by
  CipherOS' `core/Makefile` at all -- it does not create
  `$(PRODUCT_OUT)/kernel`, while `bootimage-to-kernel` and the vintf packaging
  rules both need that file. The device therefore installs it explicitly:
  `Android.mk` copies `prebuilt/Image` to `$(PRODUCT_OUT)/kernel` and
  `prebuilt/dtb.img` to `$(PRODUCT_OUT)/dtb.img`, `BoardConfig.mk` points
  `BOARD_PREBUILT_DTBOIMAGE` at `prebuilt/dtbo.img`, and `stage_build` seeds the
  kernel path so a fresh checkout can start without one. The same commit deleted
  LineageOS' `dt_image.mk`, which is why `dtb.img`/`dtbo.img` have to be shipped
  as prebuilts too -- `scripts/build-all.sh kernel` builds and stages all three.
  `PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false` (device.mk) keeps the
  OTA-only kernel metadata extraction out of the way for the 4.14 image.
- `vendor/cipher/build/soong/Android.bp` provides the `lineage*Vars` soong config
  module types plus `kernel_headers { name: "device_kernel_headers_system" }`.
  It does *not* provide `generated_kernel_header_defaults`, so the CAF kernel
  header wrappers still need the shim published by
  `scripts/build-all.sh` into `vendor/miatoll-kernel-headers`.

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

### Fast policy iteration

`scripts/build-all.sh sepolicy` compiles only
`plat_sepolicy.cil`, `system_ext_sepolicy.cil.bundled`,
`product_sepolicy.cil.bundled` and `vendor_sepolicy.{unversioned.,}cil`
(~1 minute), then **fixes and retries by itself**: `sepolicy_autofix()` parses
checkpolicy/secilc output and comments out exactly what was rejected —
`path.te:NN:ERROR 'attribute X is not declared'` and the
`allow at … from path.te:NN` rules named by a `neverallow check failed` — up to
six attempts. Full log: `out/sepolicy-check.log`.

`build` runs the same fixer on its own log (`out/build.log`), so a policy
rejection no longer costs a full cycle no matter which stage you start.
`SEPOLICY_ALWAYS_PRUNE` lists attributes the build has proven dead even though
some directory the build never compiles appears to declare them (currently the
datafactory QTI pair).

The stage stops when the remaining errors need a judgement call (a missing type
definition rather than a dangling reference) and says so.

### Missing vendor HAL attributes

The declarations are emitted twice on purpose. `checkpolicy` parses the
concatenated policy in order, so an attribute declared in
`device/xiaomi/miatoll/sepolicy/vendor` (listed after `device/qcom/...`) is
still "not declared" at the point the qcom tree's own rules are read. The same
generated block is therefore also injected between `# BEGIN generated by
build-all.sh` markers into
`device/qcom/sepolicy_vndr/legacy-um/generic/vendor/common/attribute/attributes`,
which sorts before the `.te` files that reference them. Only the exact missing
names are declared (`attribute vendor_hal_x_client;`), never a whole family, so
already-declared attributes are not redeclared.

Policy in `device/qcom/sepolicy_vndr` and `device/lineage/sepolicy` references
`vendor_hal_*` attributes whose declaring HAL repo is not synced here (perf,
camera postproc, datafactory, …). Deleting the rules that use them destroys real
policy — it took out audio and camera sizing rules — so the build **declares**
them instead: `write_missing_vendor_hal_decls()` writes
`sepolicy/vendor/zz_generated_vendor_hal.te` (gitignored) containing
`vendor_hal_attribute(<hal>)` for every missing attribute family and
`type <x>, hwservice_manager_type;` for missing hwservice types.

Static pruning of dangling references is now report-only; set
`SEPOLICY_PRUNE_STATIC=1` to re-enable it. Compiler-driven fixes
(`sepolicy_autofix`) still run, and refuse to touch `type`/`attribute`
declarations.

### Sepolicy patches

Seventeen's `domain.te` neverallows forbid, for *every* domain,
`self:capability { dac_override dac_read_search sys_rawio }` and any
`write/create/setattr/relabelfrom/relabelto/append/unlink/link/rename` on
`system_file`, `system_data_file` and `rootfs`. Yet
`system/sepolicy/private/update_engine.te` still grants exactly that (historic
AOSP policy), so `checkpolicy` aborts with `neverallow check failed` and
`Failed to build policydb`.

`stage_patch` rewrites every `allow update_engine` rule: forbidden capabilities
are dropped, forbidden types are split out of multi-type rules and left with
read-only permissions, and rules that end up empty are commented out. The
device tree adds no `update_engine` rules of its own. The lost permissions were
already unusable -- a neverallow makes them unreachable -- so nothing changes at
runtime except that `update_engine` cannot write `/data`, which only matters for
in-OS OTA.

Device and vendor policy trees also reference `vendor_hal_<hal>_client/_server`
attributes that only exist when that HAL's sepolicy ships its
`hal_attribute(...)` declaration. Seventeen no longer carries every HAL, so
`prune_undeclared_vendor_hal_policy` collects declarations from all policy trees
(`system/sepolicy` is read-only, used purely as a source of declarations) and
comments out only the rules whose `vendor_hal_*` attribute is genuinely
undeclared -- soter and datafactory so far.

### Kernel headers vs bionic

`prebuilt/kernel-headers` is a raw `headers_install` tree, and soong places it on
the `-isystem` path *ahead of* `bionic/libc/include`, so it shadows bionic's
sanitized copy in `bionic/libc/kernel/uapi`.

That shadowing is intentional: QCOM kernels add defines bionic's generic copy
does not have -- `drm/drm_fourcc.h` carries `DRM_FORMAT_MOD_QCOM_TILE/_DX/_TIGHT`,
which the display gralloc needs.

It stops being harmless where bionic deliberately rewrites a header to own the
ABI. `asm-generic/signal.h` declares `struct sigaction` outright while bionic
builds it from `__SIGACTION_BODY`, so ours winning gives
`redefinition of 'sigaction'`. `scripts/build-all.sh` therefore drops exactly the
headers in `KERNEL_HEADERS_BIONIC_OWNED` (`asm/signal.h`,
`asm-generic/signal.h`, `asm-generic/signal-defs.h`) and leaves everything else
shadowing bionic on purpose. If a future conflict appears in another header,
add its path to that list rather than widening the prune.

`sync_kernel_headers_from_kernel_out()` restores any header missing from the
prebuilt tree using the kernel's own `out/usr/include`, so a tree damaged by an
over-wide prune heals on the next build.

### Vendored shims (not from a synced repo)

`protobuf-compat/` and `compat/` carry the few prebuilts and VNDK shims the QTI
blobs in `vendor/xiaomi/miatoll` and the Dolby blobs link against, because CipherOS does not sync
LineageOS' `hardware/lineage/compat` (it clashes with CipherOS on the 21.12
protobuf vendorcompat modules):

| module | why |
| --- | --- |
| `libprotobuf-cpp-{full,lite}-3.9.1-vendorcompat` | blobs were built against protobuf 3.9.1; CipherOS only ships 21.12 |
| `libcrypto_shim`, `libinput_shim`, `libpiex_shim`, `libtinyxml2-v34`, `libui-v34` | VNDK shims the vendor blobs link |
| `libavservices_minijail_vendor`, `libcodec2_shim`, `libstagefright_foundation-v33` | needed by the Dolby blobs |

Both directories are staged by the scripts into `vendor/miatoll-compat/`, whose
`Android.bp` is generated from the `modules-*.bp.in` files: the shims are linked
from several soong namespaces (`vendor/xiaomi/miatoll`, `vendor/dolby/prebuilts`)
and only a root-namespace module is visible to all of them.

Module list, sources and prebuilts are taken from
`LineageOS/android_hardware_lineage_compat` @ `lineage-24.0`.

### `scripts/check-deps.sh`

soong reports undefined modules one build at a time. This walks every
`Android.bp` in the tree and prints, in one go, which of the modules the miatoll
blobs link are defined nowhere:

```bash
TREE=~/cipher bash scripts/check-deps.sh
```

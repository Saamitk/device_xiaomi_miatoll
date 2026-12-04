#!/usr/bin/env bash
#
# SPDX-License-Identifier: Apache-2.0
#
# One-shot build helper for CipherOS 17 on miatoll.
#
# Usage (from anywhere):
#   bash scripts/build-all.sh prep     # repo init + device tree + local manifest + repo sync
#   bash scripts/build-all.sh kernel   # build SKYNET -> device/xiaomi/miatoll/prebuilt/Image
#   bash scripts/build-all.sh patch    # register the Dolby codecs in media_codecs.xml
#   bash scripts/build-all.sh build    # lunch + m bacon
#   bash scripts/build-all.sh all      # prep + kernel + patch + build
#
# Everything is resumable: re-running a stage skips what is already done.
#
# Environment overrides:
#   TREE=~/cipher            source root                (default: ~/cipher)
#   JOBS=$(nproc)            build parallelism
#   SYNC_JOBS=4              repo sync parallelism (low on purpose: GitHub rate limits)
#   NO_KSU=1                  drop BakaSU/SUSFS from the kernel (default: 1)
#   SKIP_KERNEL_CHECK=1       start the ROM build before the kernel is ready
#   CLANG_DIR=~/bin/clang    proton-clang checkout      (default: ~/bin/clang)
#   DEVICE_REPO=<git url>    device tree to clone       (default: Saamitk/device_xiaomi_miatoll)
#   DEVICE_BRANCH=17         device tree branch
#   LUNCH_TARGET=...         default: cipher_miatoll-cp4a-user
#   CIPHER_GAPPS=true        build with GApps (default: vanilla)
#   CIPHER_OFFICIAL=true     maintainer/official build

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVICE_TREE="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [[ -d "${DEVICE_TREE}/../../../.repo" ]]; then
    TREE="${TREE:-$(cd "${DEVICE_TREE}/../../.." && pwd)}"
else
    TREE="${TREE:-$HOME/cipher}"
fi

JOBS="${JOBS:-$(nproc --all)}"
SYNC_JOBS="${SYNC_JOBS:-4}"
# SKYNET ships BakaSU/SUSFS in-tree; the ROM ships rootless (17S flavour)
NO_KSU="${NO_KSU:-1}"
CLANG_DIR="${CLANG_DIR:-$HOME/bin/clang}"
DEVICE_REPO="${DEVICE_REPO:-https://github.com/Saamitk/device_xiaomi_miatoll.git}"
DEVICE_BRANCH="${DEVICE_BRANCH:-17}"
MANIFEST_URL="${MANIFEST_URL:-https://github.com/CipherOS/android_manifest.git}"
MANIFEST_BRANCH="${MANIFEST_BRANCH:-seventeen}"
LUNCH_TARGET="${LUNCH_TARGET:-cipher_miatoll-cp4a-user}"
DEVICE_DIR="${TREE}/device/xiaomi/miatoll"
MEDIA_XML="${TREE}/hardware/qcom-caf/sm8150/media/conf_files/atoll/media_codecs.xml"

log() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
die() { printf '\n\033[1;31m!! %s\033[0m\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# ---------------------------------------------------------------- prep --------
# The local manifest only gets installed by 'prep', and repos added to it later
# are not fetched by an incremental 'm bacon'. Install it and sync the projects
# whose marker file is missing, so 'build' stays self-sufficient.
ensure_projects() {
    local mf=".repo/local_manifests/00-miatoll.xml"
    mkdir -p .repo/local_manifests
    if ! cmp -s "${DEVICE_DIR}/local_manifests/miatoll.xml" "$mf"; then
        cp "${DEVICE_DIR}/local_manifests/miatoll.xml" "$mf"
        log "installed local manifest"
    fi
    local missing=()
    local entry path marker
    for entry in \
        "vendor/qcom/opensource/interfaces:display/config/2.0/Android.bp" \
        "external/json-c:json_object.c" \
        "vendor/dolby:" \
        "hardware/sony/timekeep:" \
        "device/xiaomi/miuicamera-miatoll:" \
        "vendor/xiaomi/miuicamera-miatoll:"; do
        path="${entry%%:*}"
        marker="${entry#*:}"
        # an empty marker only asks whether the checkout exists at all
        if [[ -z "$marker" ]]; then
            [[ -d "$path" && -n "$(ls -A "$path" 2>/dev/null)" ]] && continue
        elif [[ -e "${path}/${marker}" ]]; then
            continue
        fi
        missing+=("$path")
    done
    if ((${#missing[@]})); then
        log "syncing missing projects: ${missing[*]}"
        repo sync -j"${SYNC_JOBS}" "${missing[@]}" || \
            die "could not sync ${missing[*]}"
        # soong caches the Android.bp file list, so a freshly synced repo is not
        # scanned until that cache is dropped (new modules read as undefined)
        rm -rf "${TREE}/out/.module_paths"
        log "dropped out/.module_paths so soong rescans Android.bp files"
    fi
}

stage_prep() {
    have git || die "install git"
    mkdir -p "$TREE"
    cd "$TREE"

    if ! have repo; then
        log "installing the repo launcher into ~/bin"
        mkdir -p "$HOME/bin"
        curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo \
            -o "$HOME/bin/repo"
        chmod a+x "$HOME/bin/repo"
        export PATH="$HOME/bin:$PATH"
    fi

    if [[ ! -d .repo ]]; then
        log "repo init $MANIFEST_BRANCH"
        repo init -u "$MANIFEST_URL" -b "$MANIFEST_BRANCH" --git-lfs
    fi

    if [[ ! -f "${DEVICE_DIR}/cipher_miatoll.mk" ]]; then
        log "cloning the device tree ($DEVICE_BRANCH)"
        mkdir -p device/xiaomi
        git clone -b "$DEVICE_BRANCH" "$DEVICE_REPO" "$DEVICE_DIR"
    fi

    mkdir -p "${DEVICE_DIR}/prebuilt/kernel-headers"
    : > "${DEVICE_DIR}/prebuilt/kernel-headers/.keep"
    write_kernel_header_defaults

    log "installing the local manifest"
    mkdir -p .repo/local_manifests
    cp "${DEVICE_DIR}/local_manifests/miatoll.xml" \
       .repo/local_manifests/00-miatoll.xml

    log "repo sync -j${SYNC_JOBS} (this is the long one; GitHub rate limits)"
    repo sync -c -j"$SYNC_JOBS" --force-sync --no-clone-bundle --no-tags --prune

    log "synced. key paths:"
    for p in vendor/xiaomi/miatoll vendor/xiaomi/miuicamera-miatoll \
             device/xiaomi/miuicamera-miatoll vendor/dolby \
             kernel/xiaomi/sm6250 hardware/xiaomi hardware/sony/timekeep \
             hardware/qcom-caf/sm8150/media; do
        if [[ -e "$p" ]]; then echo "  ok   $p"; else echo "  MISSING $p"; fi
    done
}

# -------------------------------------------------------------- kernel --------
stage_kernel() {
    local kdir="${TREE}/kernel/xiaomi/sm6250"
    [[ -d "$kdir" ]] || die "no kernel at $kdir -- run 'prep' first"
    [[ -f "$kdir/Makefile" ]] || die "$kdir is not a kernel source tree"

    if [[ ! -x "${CLANG_DIR}/bin/clang" ]]; then
        log "fetching proton-clang into $CLANG_DIR"
        git clone --depth 1 https://github.com/kdrag0n/proton-clang.git "$CLANG_DIR"
    fi

    # proton-clang ships an old GNU ld in bin/ld. build.sh sets HOSTLD=ld and
    # prepends the clang dir to PATH, so host tools (fixdep et al.) would be
    # linked with a binutils that cannot read glibc >= 2.38 (.relr.dyn) ->
    # "ld: unknown type [0x13] section `.relr.dyn'". Drop it, keep ld.lld.
    if [[ -e "${CLANG_DIR}/bin/ld" ]]; then
        rm -f "${CLANG_DIR}/bin/ld"
        log "removed ${CLANG_DIR}/bin/ld so HOSTLD resolves to the system ld"
    fi
    command -v ld >/dev/null 2>&1 || die "no host ld in PATH (install binutils)"
    log "host ld: $(command -v ld) -- $(ld --version | head -n1)"

    cd "$kdir"
    local ksu_args=()
    if [[ "$NO_KSU" == "1" ]]; then
        ksu_args+=(--no-ksu)
    fi
    log "building SKYNET (Image, -j${JOBS}, NO_KSU=${NO_KSU})"
    ./scripts/build.sh --clang-dir "${CLANG_DIR}/bin" --jobs "$JOBS" \
                       --no-polly --target Image "${ksu_args[@]}"

    [[ -f "${kdir}/out/arch/arm64/boot/Image" ]] || die "kernel Image not produced"
    mkdir -p "${DEVICE_DIR}/prebuilt"
    cp "${kdir}/out/arch/arm64/boot/Image" "${DEVICE_DIR}/prebuilt/Image"
    log "kernel copied to ${DEVICE_DIR}/prebuilt/Image"

    # TARGET_BOARD_KERNEL_HEADERS points here; the CAF HALs compile against it
    log "installing kernel UAPI headers"
    make -C "$kdir" O="${kdir}/out" ARCH=arm64 HOSTCC=gcc HOSTCXX=g++ \
         INSTALL_HDR_PATH="${kdir}/out/usr" headers_install >/dev/null
    # build/make/core/config.mk requires TARGET_BOARD_KERNEL_HEADERS entries to
    # end in "kernel-headers", and that directory is itself the include root
    rm -rf "${DEVICE_DIR}/prebuilt/kernel-headers"
    mkdir -p "${DEVICE_DIR}/prebuilt/kernel-headers"
    : > "${DEVICE_DIR}/prebuilt/kernel-headers/.keep"
    cp -a "${kdir}/out/usr/include/." "${DEVICE_DIR}/prebuilt/kernel-headers/"
    log "kernel headers copied to ${DEVICE_DIR}/prebuilt/kernel-headers"
    ls "${DEVICE_DIR}/prebuilt/kernel-headers" | head -5
    write_kernel_header_defaults
    cp -a "${DEVICE_DIR}/prebuilt/kernel-headers/." \
          "${TREE}/vendor/miatoll-kernel-headers/include/"
    log "kernel headers published to vendor/miatoll-kernel-headers/include"
}

# --------------------------------------------------------------- patch --------
# The CAF repos we sync put `defaults: ["generated_kernel_header_defaults"]` on
# their kernel header wrappers; on LineageOS that lives in
# vendor/lineage/build/soong, which CipherOS does not have. The device tree is
# in its own soong namespace (vendor/xiaomi/miatoll imports it, and that file is
# auto-generated), so the defaults have to be published from a directory in the
# root namespace instead: this one, generated outside the device tree.
write_kernel_header_defaults() {
    local root="${TREE}/vendor/miatoll-kernel-headers"
    mkdir -p "${root}/include"
    cat > "${root}/Android.bp" <<'BPEOF'
// Generated by device/xiaomi/miatoll/scripts/build-all.sh -- do not edit.
//
// CipherOS' vendor/cipher/build/soong dropped the kernel header cc_defaults
// that LineageOS keeps in vendor/lineage/build/soong, but the CAF repos put
// defaults: ["generated_kernel_header_defaults"] on their kernel header
// wrappers, and those modules are in the root namespace. Exporting the UAPI
// headers as a source include dir keeps the wrappers variant neutral (they have
// platform, vendor and recovery variants), unlike depending on build/soong's
// vendor-only device_kernel_headers module.
cc_defaults {
    name: "generated_kernel_header_defaults",
    export_include_dirs: ["include"],
    vendor_available: true,
    recovery_available: true,
}

cc_defaults {
    name: "prebuilt_kernel_header_defaults",
    export_include_dirs: ["include"],
    vendor_available: true,
    recovery_available: true,
}
BPEOF
}

patch_dolby_codecs() {
    [[ -f "$MEDIA_XML" ]] || die "missing $MEDIA_XML -- run 'prep' first"
    if grep -q 'media_codecs_dolby.xml' "$MEDIA_XML"; then
        log "Dolby codecs already registered"
        return 0
    fi
    log "registering Dolby codecs in atoll/media_codecs.xml"
    sed -i 's|<MediaCodecs>|<MediaCodecs>\n    <Include href="media_codecs_dolby.xml" />|' \
        "$MEDIA_XML"
    grep -q 'media_codecs_dolby.xml' "$MEDIA_XML" \
        || die "patch failed, add the Include by hand (see README)"
    log "patched"
}

# hardware/qcom-caf/common declares the /vendor mount points as LineageOS
# "mkdir" Soong modules. CipherOS' build/soong has no mkdir module type
# (vendor/cipher/build/soong has no mkdir plugin), so soong bootstrap dies with
# 'unrecognized module type "mkdir"'. The directories themselves are created by
# placeholder files from device.mk instead.
patch_vendor_mkdir() {
    local f="${TREE}/hardware/qcom-caf/common/Android.bp"
    if [[ ! -f "$f" ]]; then
        log "no hardware/qcom-caf/common -- skipping the mkdir patch"
        return 0
    fi
    if ! grep -q '^mkdir {' "$f"; then
        log "mkdir modules already removed from hardware/qcom-caf/common"
        return 0
    fi
    log "removing mkdir modules from hardware/qcom-caf/common/Android.bp"
    python3 - "$f" <<'PYEOF'
import re, sys
path = sys.argv[1]
src = open(path).read()
count = len(re.findall(r'(?m)^mkdir \{', src))
src = re.sub(r'(?ms)^mkdir \{\n.*?^\}\n', '', src)
open(path, 'w').write(src)
print("  removed %d mkdir module(s)" % count)
PYEOF
    grep -q '^mkdir {' "$f" && die "could not remove the mkdir modules, patch by hand"
    log "patched"
}

# Some Lineage CAF repos put a select() into export_cflags, e.g.
#   export_cflags: select(soong_config_variable("qtidisplay", "..."), {...}),
# AOSP's soong only allows select() in properties it marks configurable, so the
# bootstrap dies with 'can't assign select statement to non-configurable
# property "export_cflags"'. Nothing on this device sets SOONG_CONFIG_qtidisplay,
# so every one of those selects already resolves to its ``default`` (empty) -
# replacing the expression with [] keeps the build identical.
patch_export_cflags_select() {
    python3 - "$TREE" <<'PYEOF'
import glob, os, sys

tree = sys.argv[1]
roots = [os.path.join(tree, "hardware/qcom-caf"), os.path.join(tree, "vendor/qcom")]


def fix(path):
    src = open(path).read()
    if "export_cflags:" not in src:
        return False
    out, i, changed = [], 0, False
    while True:
        j = src.find("export_cflags:", i)
        if j < 0:
            out.append(src[i:])
            break
        out.append(src[i:j])
        k, depth = j + len("export_cflags:"), 0
        while k < len(src):
            c = src[k]
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            elif c == "," and depth <= 0:
                break
            k += 1
        seg = src[j:k]
        if "select(" in seg:
            out.append("export_cflags: []")
            changed = True
        else:
            out.append(seg)
        i = k
    if changed:
        open(path, "w").write("".join(out))
    return changed


count = 0
for root in roots:
    for path in glob.glob(os.path.join(root, "**", "Android.bp"), recursive=True):
        if fix(path):
            count += 1
            print("  patched " + os.path.relpath(path, tree))
print("  %d file(s) patched" % count)
PYEOF
    log "export_cflags select() handled"
}

# The kernel header cc_defaults now live in the device tree's own Android.bp
# (they must be in the root namespace for hardware/qcom-caf to see them), so all
# this stage has to do is remove the block older revisions of this script
# appended to vendor/cipher/build/soong/Android.bp. That block referenced the
# vendor-only device_kernel_headers module from modules that also have platform
# variants, which soong rejects.
patch_cipher_kernel_headers() {
    local f="${TREE}/vendor/cipher/build/soong/Android.bp"
    [[ -f "$f" ]] || return 0
    local marker="added by device/xiaomi/miatoll"
    if ! grep -qF -- "$marker" "$f"; then
        log "no stale kernel header block in vendor/cipher/build/soong"
        return 0
    fi
    python3 - "$f" "$marker" <<'PYEOF'
import sys
path, marker = sys.argv[1], sys.argv[2]
with open(path) as fh:
    lines = fh.readlines()
out = []
for line in lines:
    if marker in line:
        while out and not out[-1].strip():
            out.pop()
        break
    out.append(line)
with open(path, "w") as fh:
    fh.writelines(out)
PYEOF
    log "removed stale kernel header block from vendor/cipher/build/soong"
}

# build/soong/Android.bp defines device_kernel_headers as vendor-only. CipherOS'
# cc/cc.go rewrites every header_libs entry named "generated_kernel_headers" or
# "qti_kernel_headers" to "device_kernel_headers", so platform modules that ask
# for kernel headers (hardware/xiaomi's libudfps_extension.xiaomi, for instance)
# fail with "missing variant: os:android". Make the module vendor_available so it
# gets a platform variant too; it is header-only, so nothing else changes.
patch_device_kernel_headers() {
    local f="${TREE}/build/soong/Android.bp"
    [[ -f "$f" ]] || { log "no build/soong/Android.bp -- skipping"; return 0; }
    python3 - "$f" <<'PYEOF'
import re, sys
path = sys.argv[1]
src = open(path).read()
m = re.search(r'kernel_headers\s*\{[^}]*?name:\s*"device_kernel_headers"[^}]*?\}', src, re.S)
if not m:
    print("no device_kernel_headers block found")
    sys.exit(0)
block = m.group(0)
if "vendor_available: true" in block:
    print("already vendor_available")
    sys.exit(0)
new = block.replace("vendor: true,", "vendor_available: true,")
if new == block:
    new = block.replace('name: "device_kernel_headers",',
                        'name: "device_kernel_headers",\n    vendor_available: true,')
open(path, "w").write(src[:m.start()] + new + src[m.end():])
print("patched")
PYEOF
}

# hardware/xiaomi ships XiaomiEsimSwitcher (an eSIM helper for Xiaomi CN
# devices; nothing installs it on miatoll) and lists
# org.lineageos.settings.resources in its static_libs. That module comes from
# LineageOS' resource repos, which CipherOS does not carry, and soong fails
# analysis on the undefined dependency even though the app is never built.
patch_xiaomi_esim_switcher() {
    local f="${TREE}/hardware/xiaomi/packages/EsimSwitcher/Android.bp"
    [[ -f "$f" ]] || { log "no XiaomiEsimSwitcher -- skipping"; return 0; }
    if ! grep -q 'org.lineageos.settings.resources' "$f"; then
        log "XiaomiEsimSwitcher already clean"
        return 0
    fi
    python3 - "$f" <<'PYEOF'
import sys
path = sys.argv[1]
lines = open(path).readlines()
out = [l for l in lines if "org.lineageos.settings.resources" not in l]
open(path, "w").writelines(out)
print("dropped org.lineageos.settings.resources")
PYEOF
    log "patched hardware/xiaomi/packages/EsimSwitcher/Android.bp"
}

stage_patch() {
    patch_dolby_codecs
    patch_vendor_mkdir
    patch_export_cflags_select
    patch_cipher_kernel_headers
    patch_device_kernel_headers
    patch_xiaomi_esim_switcher
}

# --------------------------------------------------------------- build --------
stage_build() {
    cd "$TREE"
    [[ -f build/envsetup.sh ]] || die "no build/envsetup.sh in $TREE -- run 'prep' first"
    if [[ ! -s "${DEVICE_DIR}/prebuilt/Image" ]]; then
        if [[ "${SKIP_KERNEL_CHECK:-0}" == "1" ]]; then
            log "WARNING: no prebuilt/Image yet; starting the ROM build anyway."
            log "         m bacon will fail at boot.img packaging unless the"
            log "         kernel lands in ${DEVICE_DIR}/prebuilt/Image first"
            log "         (re-run 'm bacon' afterwards, it is incremental)."
        else
            die "no kernel image -- run 'kernel' first (or SKIP_KERNEL_CHECK=1 to compile in parallel)"
        fi
    fi

    ensure_projects

    # the CAF kernel header wrappers need generated_kernel_header_defaults to
    # exist before soong analyses Android.bp files
    write_kernel_header_defaults
    local kh_inc="${TREE}/vendor/miatoll-kernel-headers/include"
    if [[ -z "$(ls -A "$kh_inc" 2>/dev/null)" && -n "$(ls -A "${DEVICE_DIR}/prebuilt/kernel-headers" 2>/dev/null)" ]]; then
        cp -a "${DEVICE_DIR}/prebuilt/kernel-headers/." "$kh_inc/"
        log "published kernel headers to vendor/miatoll-kernel-headers/include"
    fi

    if have ccache; then
        export USE_CCACHE=1
        export CCACHE_EXEC="$(command -v ccache)"
        export CCACHE_DIR="${CCACHE_DIR:-$HOME/.ccache}"
        ccache -M 50G -F 0 >/dev/null
    fi

    export CIPHER_GAPPS="${CIPHER_GAPPS:-false}"
    export CIPHER_OFFICIAL="${CIPHER_OFFICIAL:-false}"

    log "lunch $LUNCH_TARGET (GAPPS=$CIPHER_GAPPS OFFICIAL=$CIPHER_OFFICIAL)"
    # shellcheck disable=SC1091
    source build/envsetup.sh
    lunch "$LUNCH_TARGET"

    log "m bacon -j${JOBS} -- grab a coffee"
    m bacon -j"$JOBS"

    log "done:"
    ls -1 "${TREE}/out/target/product/miatoll/" | grep -E '^CipherOS.*\.zip$' || true
}

# ---------------------------------------------------------------- main --------
case "${1:-}" in
    prep)   stage_prep ;;
    kernel) stage_kernel ;;
    patch)  stage_patch ;;
    build)  stage_build ;;
    all)
        stage_prep
        stage_kernel
        stage_patch
        stage_build
        ;;
    ""|help|-h|--help)
        sed -n '5,22p' "${BASH_SOURCE[0]}"
        ;;
    *)
        printf 'unknown stage: %s (try help)\n' "$1" >&2
        exit 1
        ;;
esac

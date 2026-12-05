#!/usr/bin/env bash
#
# Reports modules that the miatoll blobs reference but that no Android.bp in the
# source tree defines. soong reports these one build at a time ("depends on
# undefined module ..."), which is slow; this does the whole set in one pass.
#
# Usage:
#   TREE=~/cipher bash scripts/check-deps.sh
#
set -uo pipefail

TREE="${TREE:-$HOME/cipher}"
VENDOR_BP="${TREE}/vendor/xiaomi/miatoll/Android.bp"

if [[ ! -f "$VENDOR_BP" ]]; then
    echo "!! $VENDOR_BP not found -- set TREE=/path/to/cipher"
    exit 1
fi

python3 - "$TREE" "$VENDOR_BP" <<'PY'
import os
import re
import sys

tree, vbp = sys.argv[1], sys.argv[2]

with open(vbp, errors="replace") as fh:
    vendor = fh.read()

defined = set(re.findall(r'name:\s*"([^"]+)"', vendor))

referenced = set()
for prop in ("shared_libs", "static_libs", "whole_static_libs", "header_libs"):
    for match in re.finditer(prop + r':\s*\[(.*?)\]', vendor, re.S):
        referenced |= set(re.findall(r'"([^"]+)"', match.group(1)))

# every module name defined anywhere in the tree
skip = {".repo", ".git", "out"}
allmods = set()
for root, dirs, files in os.walk(tree):
    dirs[:] = [d for d in dirs if d not in skip]
    if "Android.bp" in files:
        try:
            with open(os.path.join(root, "Android.bp"), errors="replace") as fh:
                allmods |= set(re.findall(r'name:\s*"([^"]+)"', fh.read()))
        except OSError:
            pass

def is_defined(name):
    """AIDL/HIDL backends generate <interface>-V<n>-<backend> modules that have no
    `name:` of their own in any Android.bp, so match them by their base name."""
    if name in allmods:
        return True
    base = re.split(r"-V\d+", name)[0]
    base = re.sub(r"-(cpp|ndk|java|rust|source)$", "", base)
    return base in allmods


missing = sorted(m for m in referenced - defined if not is_defined(m))

print("referenced by the vendor blobs : %d" % len(referenced))
print("defined by the vendor tree    : %d" % len(defined))
print("module names in the tree      : %d" % len(allmods))
print()
if not missing:
    print("nothing missing")
    sys.exit(0)

print("MISSING (%d):" % len(missing))
for name in missing:
    print("   ", name)
PY

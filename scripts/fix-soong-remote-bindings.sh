#!/usr/bin/env bash
#
# Stop soong 17 from emitting remote-execution metadata into the ninja file.
#
# Symptom (plain ninja, i.e. SOONG_NINJA=ninja -- siso understands these keys):
#
#   FAILED: ninja: out/soong/build.<product>.ninja:959: unexpected variable 'remote_enabled'
#       remote_enabled = true
#   FAILED: ninja: out/soong/build.<product>.ninja:888: unexpected variable 'remote_platform_ref'
#       remote_platform_ref = default
#
# Cause: soong tags rules that may run on a remote worker, in two places:
#   1. android.RuleBuilder.Remote(...)          -- python, proto, genrule rules
#   2. Remote:/RemotePlatform:/RemoteTimeout:   -- inside BuildParams literals
#      (cc/builder.go, java/builder.go, java/aapt2.go, java/dex.go,
#       java/kotlin.go, python/builder.go, rust/builder.go, ...)
# blueprint serialises that status as extra bindings inside the rule block, and
# ninja's rule parser only accepts the reserved bindings (command, depfile,
# deps, description, pool, restat, generator, rspfile, ...). It dies on the
# first unknown key, which is why you see one, fix it, and get the next one.
#
# This script clears both sources, and as a second line of defence comments out
# any remote_* binding that still gets emitted. Everything is idempotent.
#
# Usage:
#   TREE=/path/to/cipher bash fix-soong-remote-bindings.sh
#   # or, from the tree root:
#   bash fix-soong-remote-bindings.sh
#
# Nothing here affects local builds: zero is the "local" default, so rules
# simply run locally instead of being tagged as remotely eligible.
#
set -euo pipefail

TREE="${TREE:-$(pwd)}"
SOONG="${TREE}/build/soong"
BLUEPRINT="${TREE}/build/blueprint"

log() { printf '==> %s\n' "$*"; }

[[ -d "$SOONG" ]] || { echo "no build/soong under ${TREE} -- set TREE=/path/to/tree" >&2; exit 1; }

# ---------------------------------------------------------------- soong -------
# 1) RuleBuilder.Remote() becomes a no-op.
f="${SOONG}/android/rule_builder.go"
if [[ -f "$f" ]] && ! grep -q 'keep rules local (fix-soong-remote-bindings)' "$f"; then
    python3 - "$f" <<'PYEOF'
import sys
path = sys.argv[1]
src = open(path).read()
sig = "func (r *RuleBuilder) Remote(options ...RuleBuilderRemoteOptions) *RuleBuilder {\n"
if sig not in src:
    raise SystemExit("Remote() signature not found -- soong changed, update this script")
marker = "\t// keep rules local (fix-soong-remote-bindings)\n\treturn r\n"
open(path, "w").write(src.replace(sig, sig + marker, 1))
print("RuleBuilder.Remote() now returns immediately")
PYEOF
    log "patched build/soong/android/rule_builder.go"
else
    log "RuleBuilder.Remote() already a no-op"
fi

# 2) Drop Remote:/RemotePlatform:/RemoteTimeout: fields from BuildParams literals.
#    android/metrics.go is skipped (its Remote field is an unrelated protobuf one).
mapfile -t files < <(grep -rlE '^[[:space:]]*(Remote|RemotePlatform|RemoteTimeout):' \
    "$SOONG" --include=*.go 2>/dev/null \
    | grep -v '_test\.go$' | grep -v '/android/metrics\.go$' || true)

if [[ ${#files[@]} -eq 0 ]]; then
    log "no Remote fields left in build/soong"
else
    python3 - "${files[@]}" <<'PYEOF'
import re
import sys

field = re.compile(r'(?m)^[ \t]*(Remote|RemotePlatform|RemoteTimeout):[^\n]*\n')
for path in sys.argv[1:]:
    src = open(path).read()
    new = field.sub('', src)
    if new != src:
        open(path, "w").write(new)
        print("cleared Remote fields in", path)
PYEOF
    log "cleared Remote fields in build/soong"
fi

# ------------------------------------------------------------- blueprint ------
# Second line of defence: even if a rule is still tagged remote, emit the
# bindings as ninja comments. "#" is legal anywhere in a ninja file, rule
# blocks included, and it is inserted inside the Go string literal only, so the
# source still compiles and names like "remote_pool" are untouched.
if [[ -d "$BLUEPRINT" ]]; then
    mapfile -t bp < <(grep -rl 'remote_' "$BLUEPRINT" --include=*.go 2>/dev/null || true)
    if [[ ${#bp[@]} -eq 0 ]]; then
        log "blueprint writes no remote_* bindings"
    else
        python3 - "${bp[@]}" <<'PYEOF'
import re
import sys

literal = re.compile(r'"((?:[^"\\]|\\.)*)"|`([^`]*)`')
binding = re.compile(r'(?m)^(\s*)(remote_[a-z0-9_]+)(\s*=)')

def comment(m):
    body = m.group(1) if m.group(1) is not None else m.group(2)
    quote = '"' if m.group(1) is not None else "`"
    return quote + binding.sub(r'\1#\2\3', body) + quote

for path in sys.argv[1:]:
    src = open(path).read()
    new = literal.sub(comment, src)
    if new != src:
        open(path, "w").write(new)
        print("commented out remote_* bindings in", path)
PYEOF
        log "patched build/blueprint"
    fi
else
    log "no build/blueprint -- skipped"
fi

log "done -- soong_build rebuilds on the next m invocation"

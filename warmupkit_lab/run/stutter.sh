#!/bin/bash
# The hitch of an effect's first appearance, cold and warmed, with a window (headless draws nothing).
# Usage: warmupkit_lab/run/stutter.sh [godot binary]   (default: $GODOT, else godot)
# Runs probe/stutter.tscn four times: Compatibility cold and warm, Forward+ cold and warm. Each run makes new shaders,
# so no cache helps. PASS when, on Compatibility, the warmed longest frame is under a third of the cold one, and, on
# Forward+, the warmed run compiles no pipeline while the effects appear.
set -u
cd "$(dirname "$0")/.."
GODOT_BIN="${1:-${GODOT:-godot}}"
run() {
  "$GODOT_BIN" --path . --resolution 640x360 --rendering-method "$1" res://probe/stutter.tscn -- "--warm=$2" 2>&1 |
    grep "WARMUP STUTTER" | tail -1
}
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1
compat_cold=$(run gl_compatibility 0)
compat_warm=$(run gl_compatibility 1)
plus_cold=$(run forward_plus 0)
plus_warm=$(run forward_plus 1)
printf '%s\n%s\n%s\n%s\n' "$compat_cold" "$compat_warm" "$plus_cold" "$plus_warm"
field() { echo "$1" | tr ' ' '\n' | grep "^$2=" | cut -d= -f2; }
cold_max=$(field "$compat_cold" spawn_max_ms)
warm_max=$(field "$compat_warm" spawn_max_ms)
plus_warm_pipelines=$(field "$plus_warm" pipelines)
if [ -z "$cold_max" ] || [ -z "$warm_max" ] || [ -z "$plus_warm_pipelines" ]; then
  echo "WARMUP STUTTER FAIL: a run printed nothing"
  exit 1
fi
if awk -v c="$cold_max" -v w="$warm_max" -v p="$plus_warm_pipelines" 'BEGIN { exit !(w * 3 < c && p == 0) }'; then
  echo "WARMUP STUTTER PASS (compatibility: ${cold_max} ms cold, ${warm_max} ms warm; forward+: ${plus_warm_pipelines} pipelines warm)"
else
  echo "WARMUP STUTTER FAIL (compatibility: ${cold_max} ms cold, ${warm_max} ms warm; forward+: ${plus_warm_pipelines} pipelines warm)"
  exit 1
fi

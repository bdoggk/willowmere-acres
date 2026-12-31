#!/bin/bash
# Runs bot playtesters in parallel. Usage:
#   tools/run_bots.sh OUTDIR DAYS [render] [personas...]
# "render" takes screenshots (needs xvfb-run); otherwise headless and faster.
# BOT_FROM=11 starts them on that day instead of the first (day 4 of a season is its celebration).
# Each bot gets its own X display (several "xvfb-run -a" at once can collide)
# and its own save folder, so your real save and settings are untouched.
cd "$(dirname "$0")/.."
OUT=${1:?outdir}; DAYS=${2:-3}; MODE=${3:-headless}; shift 3 2>/dev/null
PERSONAS=${@:-farmer rancher life chaos}
G=${GODOT:-/opt/godot/Godot_v4.3-stable_linux.x86_64}
mkdir -p "$OUT"
N=0
for p in $PERSONAS; do
  N=$((N + 1))
  mkdir -p "$OUT/$p/userdata"
  if [ "$MODE" = render ]; then
    ( XDG_DATA_HOME="$OUT/$p/userdata" timeout ${BOT_TIMEOUT:-7000} xvfb-run -n $((140 + N)) -s "-screen 0 1600x900x24" "$G" --path . --rendering-driver vulkan --resolution 1600x900 --fixed-fps 30 -- --bots=$p --days=$DAYS --from=${BOT_FROM:-0} --out="$OUT/$p" > "$OUT/$p/log.txt" 2>&1; echo "$p exit $?" >> "$OUT/status.txt" ) &
  else
    ( XDG_DATA_HOME="$OUT/$p/userdata" timeout ${BOT_TIMEOUT:-7000} "$G" --headless --path . --fixed-fps 30 -- --bots=$p --days=$DAYS --from=${BOT_FROM:-0} --out="$OUT/$p" > "$OUT/$p/log.txt" 2>&1; echo "$p exit $?" >> "$OUT/status.txt" ) &
  fi
done
wait

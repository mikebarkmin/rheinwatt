#!/bin/sh
# All screenshots without opening a window:  tools/shots.sh OUT_DIR [ROUTE.gpx] [DISTANCE]
# Every rider is taken on every bike: the woman on the road bike in OUT_DIR, the others in OUT_DIR/RIDER_BIKE.
# Uses the graphics card through gamescope, or slow software rendering without it.
cd "$(dirname "$0")/.." || exit 1
base=$1; shift
shoot() {   # rider, bike, parts, then route and distance
  export RIDER=$1 BIKE=$2; parts=$3; shift 3
  out=$base$([ $RIDER$BIKE = womanroad ] || echo "/${RIDER}_$BIKE"); mkdir -p "$out"
  set -- godot --path . --audio-driver Dummy -s tools/shots.gd -- "$out" "$parts" "$@"
  if command -v gamescope >/dev/null; then set -- gamescope --backend headless -W 1280 -H 720 -- "$@"
  else set -- xvfb-run -a -s "-screen 0 1280x720x24" "$@"; fi
  XDG_DATA_HOME="$out/data-$parts" LP_NUM_THREADS=4 timeout 55 "$@" 2>&1 | grep -E 'SCRIPT ERROR|fps'
}
for parts in menu,third,first side,close,pedal overview,pause,gate,finish; do shoot woman road $parts "$@" & done
shoot man cross menu,third,first "$@" &
shoot man cross side,close,pedal "$@" &
wait    # not all at once: each one is a whole game
for who in "woman cross" "man road"; do
  shoot $who third,first "$@" &
  shoot $who side,close "$@" &
done
wait

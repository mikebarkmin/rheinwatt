#!/bin/sh
# tools/look.sh tour|views|gpx|real OUT_DIR ...   see tools/look.gd and tools/real.gd. At most 4 at a time, with their own settings; adds sheets of 6 pictures each.
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d); lock=${TMPDIR:-/tmp}/cycloride-look
while :; do
	for i in 1 2 3 4; do
		exec 9>"$lock.$i"
		flock -n 9 && break 2
	done
	sleep 1
done
script=tools/look.gd; [ "$1" = real ] && script=tools/real.gd
XDG_DATA_HOME=$tmp timeout ${LIMIT:-170} gamescope --backend headless -W 1280 -H 720 -- godot --path . --audio-driver Dummy -s $script -- "$@" 2>&1 | grep -E "SCRIPT|res://.*gd:|jpg|pictures|no such" | head -${LINES_MAX:-60}
rm -r "$tmp"
if [ "$1" != views ] && [ "$1" != real ]; then
	cd "$2" && rm -f sheet_*.jpg && magick montage -label '%f' -pointsize 22 [0-9][0-9][0-9].jpg -tile 2x3 -geometry 760x428+4+4 -depth 8 -quality 86 sheet_%02d.jpg && ls sheet_*.jpg | wc -l | sed 's/$/ sheets/'
fi

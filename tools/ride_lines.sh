#!/bin/sh
# tools/ride_lines.sh OUT.jsonl   rides every street by calculation (tools/ride_lines.gd)
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d "$HOME/.cache/cycloride-city/lines.XXXXXX") || exit 1
parts=${PARTS:-6}; i=0
while [ $i -lt $parts ]; do
	XDG_DATA_HOME=$tmp/data$i godot --headless --path . -s tools/ride_lines.gd -- "$tmp/$i.jsonl" $i $parts > "$tmp/$i.log" 2>&1 &
	i=$((i + 1))
done
wait
grep -hE "ERROR|DONE" "$tmp"/*.log
cat "$tmp"/*.jsonl > "$1"; rm -r "$tmp"

#!/bin/sh
# Checks the whole city map by calculation (about two minutes) and updates the findings list. Uses its own settings folder.
cd "$(dirname "$0")/.." || exit 1
mkdir -p "$HOME/.cache/cycloride-city"
tmp=$(mktemp -d "$HOME/.cache/cycloride-city/scan.XXXXXX") || exit 1      # on disk: /tmp may be full
parts=${PARTS:-14}; i=0
while [ $i -lt $parts ]; do
	XDG_DATA_HOME=$tmp/data$i godot --headless --path . -s tools/scan.gd -- "$tmp/$i.jsonl" $i $parts > "$tmp/$i.log" 2>&1 &
	i=$((i + 1))
done
wait
grep -hE "ERROR|DONE|network:" "$tmp"/*.log
[ "$(cat "$tmp"/*.log | grep -c DONE)" = "$parts" ] || { echo "a part did not finish, see $tmp"; exit 1; }
[ -L review ] && { cat "$tmp"/*.jsonl > scan.jsonl; echo "a copy of the project: result in scan.jsonl, the shared list stays as it is"; wc -l scan.jsonl; exit; }
cat "$tmp"/*.jsonl > "$tmp/all" && cp "$tmp/all" review/scan.part && mv review/scan.part review/scan.jsonl
wc -l review/scan.jsonl

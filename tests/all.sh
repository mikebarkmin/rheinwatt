#!/bin/sh
# Runs every check side by side, in a few minutes. No sensors or window needed.
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/data"      # keeps your own settings and rides out of it
export LC_ALL= LANG=en_US.UTF-8       # the tests read English texts
godot --headless --path . --import >/dev/null 2>&1
run() { name=$1; shift; "$@" >"$tmp/$name.log" 2>&1 || touch "$tmp/failed"; }
run python python3 tests/test_bridge.py &
run streets python3 tests/test_streets.py &
run strings python3 tools/strings.py &
for t in run ride bridge_link; do run $t godot --headless --path . -s tests/$t.gd & done
run bikes env XDG_DATA_HOME="$tmp/bikes" godot --headless --path . -s tests/bikes.gd &
run osm env XDG_DATA_HOME="$tmp/osm" godot --headless --path . -s tests/osm.gd &
for t in menu music radio host plan german training houses landmarks horizon furniture things smooth signs paving feel goals progress rivals life secrets vehicles robust; do
	[ -f tests/$t.gd ] && run $t env XDG_DATA_HOME="$tmp/$t" godot --headless --path . -s tests/$t.gd &
done
for n in 1 2 3; do run tours$n env XDG_DATA_HOME="$tmp/tours$n" godot --headless --path . -s tests/tours.gd -- $n/3 & done
run city_ground godot --headless --path . -s tests/terrain.gd -- roam:Luegallee roam:Burgplatz roam:Dorfstraße roam:Gerresheim roam:Theodor-Heuss-Brücke roam:Rheinkniebrücke roam:Ehrenhof roam:Doppenbergweg &
run terrain godot --headless --path . -s tests/terrain.gd -- routes/*.gpx "$@" &
wait
csv=$(ls "$tmp"/goals/godot/app_userdata/*/rides/*.csv 2>/dev/null | head -1)      # the reader checks what the test above has saved
run fit python3 tests/test_fit.py "$(dirname "$csv")/fit/$(basename "$csv" .csv).fit" "$csv"
run roam env XDG_DATA_HOME="$tmp/roam" godot --headless --path . -s tests/roam.gd      # these two measure time, so they run alone
run city env XDG_DATA_HOME="$tmp/city" godot --headless --path . -s tests/city.gd
grep -hE '^(ok|FAIL|OK|Ran|SOMETHING)|SCRIPT ERROR|Error' "$tmp"/*.log
grep -q "SCRIPT ERROR" "$tmp"/*.log && touch "$tmp/failed"      # a test that stops half way has not passed
if [ -e "$tmp/failed" ]; then echo "SOMETHING FAILED"; exit 1; fi
echo "ALL CHECKS PASSED"

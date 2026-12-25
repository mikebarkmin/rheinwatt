#!/usr/bin/env python3
"""Checks translations/de.po against the scripts: texts without German, German that is no longer used, placeholders that do not match.
usage: python3 tools/strings.py
A new text that nobody reads (a path, a key) but that is listed here goes into QUIET."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP = {"secret_models", "mpris", "voice", "host", "music", "streets", "landmarks", "fit", "osm_land", "city_map", "city", "chunk_builder", "houses", "furniture", "gr7_calibration",
        "shore", "shore_models", "props", "paving", "stretches", "stone_bridge", "skytrain", "trams", "sound", "ghost", "cyclist", "recorder", "horizon"}
QUIET = {"RW", "AREAL BÖHLER", "CROSS", "English", "Deutsch", "Manual target", "Sim ERG", "Horizon GR7", "Assioma", "Power meter ", "Button", "OptionButton", "LineEdit", "CheckButton", "HSlider", "TooltipLabel", "Window", "picture ",
         "going on", "ease off", "not on the map", "Tour: ", "Route", " ride", "Step ", " km", "Roadworks", "CadenceResting", "Warmup",
         "Cooldown", "OTHER", "Altstadt", "Carlstadt", "level 6", "%s %d km", "to %"}
# said by bridge/sensor_bridge.py, or put together in the code
ELSEWHERE = {"Rock", "Techno", "Synthwave", "Funk", "Searching (Bluetooth)", "Searching (ANT+)", "Connection lost, retrying", "Invalid ANT+ number", "Enter an ANT+ number from 1 to 65535",
             "ANT+: no USB stick found", "Easy ride", "Steady ride", "Brisk ride", "Hard ride", "Meadow Loop", "Cloud Pass", "Rolling Hills", "Up", "Down"}
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')


def value(text):
    return text.replace("\\n", "\n").replace('\\"', '"')


def places(text):
    return re.findall(r"%[-+0-9.]*[a-z%]", text)


def german():
    text = (ROOT / "translations/de.po").read_text()
    return {value(a): value(b) for a, b in re.findall(r'^msgid "(.+)"\nmsgstr "(.*)"$', text, re.M)}


def read_by_people(s):
    """Words, not paths, keys, colours, commands or shader code."""
    if not re.search(r"[A-Za-z]{2,}", re.sub(r"%[-+0-9.]*[a-z]", "", s)): return False
    return not re.search(r"://|^[0-9a-f]{6,8}$|^[\w:/~.-]*[_/:~][\w:/.%-]*$|^[a-z0-9-]+$|^--|[;{}|~]|\\r|=%s|=$|</|: (Basic|Bearer) |application/|"
                         r"^\w+\+\d*$|^\d+ [A-Z]|^\.|^%s.%s|_%s|polar\?|stays plain|around:|cannot read|cycling-game|marks/|time_s|runtime error|\.(dat|cfg|gpx|zwo|po|json|csv|txt|new|gz|jsonl|png)$|\)\.", s)


def used():
    out = {}
    for f in sorted((ROOT / "scripts").glob("*.gd")):
        if f.stem in SKIP: continue
        for i, line in enumerate(f.read_text().splitlines(), 1):
            if line.lstrip().startswith("#"): continue
            for m in LIT.finditer(line):
                s = value(m[1])
                direct = line[:m.start()].endswith("Lang.t(") and re.search("[a-z]{2}", re.sub(r"%[-+0-9.]*[a-z]", "", s))
                if direct or s not in QUIET and read_by_people(s): out.setdefault(s, f"scripts/{f.name}:{i}")
    for t in json.loads((ROOT / "city/map/tours.json").read_text()).values():
        for s in (t["name"], t["text"], "Tour: " + t["name"]): out[s] = "city/map/tours.json"
    return out


def main():
    have, want, wrong = german(), used(), 0
    everything = "".join(f.read_text() for f in (ROOT / "scripts").glob("*.gd"))
    for s in want:
        if s not in have: wrong += 1; print("FAIL no German:", want[s], repr(s))
    for s, g in have.items():
        if places(s) != places(g): wrong += 1; print("FAIL placeholders differ:", repr(s), repr(g))
        if s not in want and s not in ELSEWHERE and '"' + s.replace('"', '\\"').replace("\n", "\\n") not in everything: wrong += 1; print("FAIL not used:", repr(s))
    if not wrong: print(f"ok every text has its German ({len(have)})")
    return wrong > 0


if __name__ == "__main__":
    sys.exit(main())

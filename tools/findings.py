"""The list of things to improve on the map (review/findings.json). Safe to use from several programs at once.

  findings.py add --by WHO --type T --severity 1|2|3 --view "lat, lon, height, heading, pitch" --text "..." [--at LAT,LON] [--picture FILE] [--cause "..."]
  findings.py list [--status open] [--type T] [--by WHO] [--district D] [--near LAT,LON,METRES] [--limit 40]
  findings.py show ID
  findings.py set ID[,ID...] --status open|fixed|closed|wrong [--note "..."] [--cause "..."]
  findings.py sync        take over review/scan.jsonl (tools/scan.sh) and what was marked in fly mode (review/marks.jsonl)
  findings.py summary

severity: 3 disturbs riding or is plainly broken, 2 looks wrong, 1 small. status: fixed = changed, not yet looked at again;
closed = checked after the change; wrong = no fault. Things the scan does not find any more are closed by sync.
"""
import argparse, collections, contextlib, fcntl, json, math, os, sys, time

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "review")
FILE = os.path.join(ROOT, "findings.json")


@contextlib.contextmanager
def store(write=True):
    os.makedirs(ROOT, exist_ok=True)
    with open(os.path.join(ROOT, ".lock"), "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        data = {"next": 1, "items": {}}
        if os.path.exists(FILE):
            with open(FILE) as f:
                data = json.load(f)
        yield data
        if write:
            with open(FILE + ".part", "w") as f:
                json.dump(data, f, ensure_ascii=False, indent=0)
            os.replace(FILE + ".part", FILE)


def metres(a, b):
    return math.hypot((a["lat"] - b["lat"]) * 111195, (a["lon"] - b["lon"]) * 69617)


def put(data, item):
    i = data["next"]
    data["next"] = i + 1
    item.update(id=i, status="open", since=time.strftime("%Y-%m-%d %H:%M"))
    data["items"][str(i)] = item
    return i


def line(x):
    return f"#{x['id']} [{x['status']}] s{x['severity']} {x['type']} | {x.get('street') or '-'} | {x.get('district', '')} | {x['text']}" + (f" (x{x['count']})" if x.get("count", 1) > 1 else "") + (f" | cause: {x['cause']}" if x.get("cause") else "") + f" | view: {x['view']}"


def sync(data):
    path = os.path.join(ROOT, "scan.jsonl")
    if os.path.exists(path):
        # the same fault within 25 m on the same street is one finding
        groups = {}
        for x in map(json.loads, open(path)):
            key = (x["type"], x["street"], x["kind"])
            for g in groups.setdefault(key, []):
                if metres(g, x) < 25:
                    g["count"] += 1
                    if x["severity"] > g["severity"]:
                        g.update({k: x[k] for k in ("severity", "text", "view", "lat", "lon")})
                    break
            else:
                groups[key].append(dict(x, by="scan", count=1))
        known = collections.defaultdict(list)
        for x in data["items"].values():
            if x["by"] == "scan":
                known[(x["type"], x["street"], x["kind"])].append(x)
        new = again = 0
        seen = set()
        for key, items in groups.items():
            for g in items:
                old = next((k for k in known[key] if k["id"] not in seen and metres(k, g) < 25), None)
                if old is None:
                    seen.add(put(data, g))
                    new += 1
                    continue
                seen.add(old["id"])
                old.update({k: g[k] for k in ("severity", "text", "view", "lat", "lon", "count")})
                if old["status"] in ("fixed", "closed"):
                    old["status"] = "open"
                    again += 1
        gone = 0
        for items in known.values():
            for x in items:
                if x["id"] not in seen and x["status"] in ("open", "fixed"):
                    x["status"] = "closed"
                    x["note"] = "the scan does not find it any more"
                    gone += 1
        print(f"scan: {new} new, {again} back again, {gone} closed")
    path = os.path.join(ROOT, "marks.jsonl")
    if os.path.exists(path):
        have = {x.get("mark") for x in data["items"].values()}
        new = 0
        for x in map(json.loads, open(path)):
            if x["mark"] not in have:
                put(data, dict(x, by="user", type="marked", severity=3))
                new += 1
        print(f"marked in fly mode: {new} new")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("do", choices=["add", "list", "show", "set", "sync", "summary"])
    p.add_argument("ids", nargs="?")
    for o in ("by", "type", "view", "text", "at", "picture", "cause", "status", "district", "near", "note", "street"):
        p.add_argument("--" + o)
    p.add_argument("--severity", type=int, choices=[1, 2, 3])
    p.add_argument("--limit", type=int, default=40)
    a = p.parse_args()
    with store(a.do in ("add", "set", "sync")) as data:
        items = data["items"]
        if a.do == "add":
            if not (a.by and a.type and a.severity and a.view and a.text) or len(a.view.split(",")) != 5:
                sys.exit("add needs --by --type --severity --view (5 numbers) --text")
            lat, lon = map(float, (a.at or ",".join(a.view.split(",")[:2])).split(","))
            x = dict(type=a.type, severity=a.severity, lat=lat, lon=lon, view=a.view, street=a.street or "", kind="", district=a.district or "", text=a.text, by=a.by)
            for o in ("picture", "cause"):
                if getattr(a, o):
                    x[o] = getattr(a, o)
            print("added", line(items[str(put(data, x))]))
        elif a.do == "show":
            print(json.dumps(items[a.ids.lstrip("#")], ensure_ascii=False, indent=1))
        elif a.do == "set":
            for i in a.ids.split(","):
                x = items[i.strip().lstrip("#")]
                for o in ("status", "note", "cause"):
                    if getattr(a, o):
                        x[o] = getattr(a, o)
                print(line(x))
        elif a.do == "sync":
            sync(data)
        elif a.do == "list":
            near = a.near and dict(zip(("lat", "lon", "m"), map(float, a.near.split(","))))
            out = [x for x in items.values() if (not a.status or x["status"] == a.status) and (not a.type or x["type"] == a.type) and (not a.by or x["by"] == a.by)
                   and (not a.severity or x["severity"] >= a.severity) and (not a.district or a.district.lower() in x.get("district", "").lower()) and (not near or metres(near, x) < near["m"])]
            out.sort(key=lambda x: (-x["severity"], x["type"], x["id"]))
            print(*[line(x) for x in out[: a.limit]], sep="\n")
            print(len(out), "in all")
        else:
            c = collections.defaultdict(collections.Counter)
            for x in items.values():
                c[(x["by"] if x["by"] in ("scan", "user") else "looked at", x["type"])][x["status"]] += 1
            for k in sorted(c):
                print(f"{k[0]:10} {k[1]:20}", dict(c[k]))


main()

class_name TransitLines extends RefCounted
## Which trams and buses run where: city/map/lines.json (tools/build_lines.py), for the words on their signs.

const FILE := "res://city/map/lines.json"
const CELL := 64.0
const LOW := ["U71", "U72", "U73", "U83"]     # light rail lines that use low-floor trams

enum {TRAM, RAIL, BUS}

static var _all: Array                  # [number, destination, kind, points]
static var _grid := {}                  # cell -> [line, piece, line, piece, ...]
static var _job := -1


## Reads the file beside the game: it takes a tenth of a second.
static func prepare() -> void:
	if _job < 0: _job = WorkerThreadPool.add_task(_load)


static func _ready_now() -> void:
	prepare()
	if _job > 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = 0


static func _load() -> void:
	if not FileAccess.file_exists(FILE): return
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for l: Array in list:
		var pts := PackedVector2Array()
		var flat: Array = l[4]
		for i in range(0, flat.size(), 2): pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		for i in pts.size() - 1:
			var steps := int(pts[i].distance_to(pts[i + 1]) / CELL) + 1
			for k in steps + 1:
				var c := Vector2i((pts[i].lerp(pts[i + 1], float(k) / steps) / CELL).floor())
				var cell: PackedInt32Array = _grid.get(c, PackedInt32Array())
				if cell.size() > 1 and cell[-2] == _all.size() and cell[-1] == i: continue
				cell.append_array([_all.size(), i])
				_grid[c] = cell
		_all.append([str(l[0]), str(l[1]), int(l[2]), pts])


## Numbers of the lines that pass a place in this direction.
static func at(p: Vector2, dir: Vector2, bus: bool, wide := 9.0) -> PackedInt32Array:
	_ready_now()
	var out := PackedInt32Array()
	var mid := Vector2i((p / CELL).floor())
	for cx in range(mid.x - 1, mid.x + 2):
		for cy in range(mid.y - 1, mid.y + 2):
			var cell: PackedInt32Array = _grid.get(Vector2i(cx, cy), PackedInt32Array())
			for i in range(0, cell.size(), 2):
				if out.has(cell[i]) or (int(_all[cell[i]][2]) == BUS) != bus: continue
				var pts: PackedVector2Array = _all[cell[i]][3]
				var a := pts[cell[i + 1]]
				var b := pts[cell[i + 1] + 1]
				if (b - a).normalized().dot(dir) > 0.85 and p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < wide: out.append(cell[i])
	return out


## A line that goes along these places, given in the order one drives: [number, destination, kind], or empty. `luck`: 0 ... 1.
static func along(places: PackedVector2Array, bus: bool, luck: float) -> Array:
	var votes := {}
	for i in places.size() - 1:
		for l in at((places[i] + places[i + 1]) / 2.0, (places[i + 1] - places[i]).normalized(), bus): votes[l] = int(votes.get(l, 0)) + 1
	if votes.is_empty(): return []
	var most: int = votes.values().max()
	var best := votes.keys().filter(func(l: int) -> bool: return votes[l] == most)
	return (_all[best[mini(int(luck * best.size()), best.size() - 1)]] as Array).slice(0, 3)


static func low_floor(line: Array) -> bool: return line.is_empty() or line[2] == TRAM or line[0] in LOW

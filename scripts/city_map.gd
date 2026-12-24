class_name CityMap extends RefCounted
## Loads the squares of the offline city map around the rider, on worker threads.

const DIR := "res://city/map"
const ROW := 0.01                  # degrees; the same grid as tools/build_map.py
const COL := 0.016
const NEAR := 640.0                # metres: everything the land may show
const FAR := 1900.0

var lands := {}                    # Vector2i(col, row) -> OsmLand, or null where there is no map
var _here := Vector2.ZERO          # where update() was asked last
var _jobs := {}                    # Vector2i -> [task, holder]
var _plane := Route.new()          # only for its projection


func _init() -> void:
	_plane._lat0 = Streets.LAT
	_plane._lon0 = Streets.LON


static func box(t: Vector2i) -> Rect2:
	var a := Streets.project((t.y + 1) * ROW, t.x * COL)
	return Rect2(a, Streets.project(t.y * ROW, (t.x + 1) * COL) - a)


## Asks for what is missing near p. Returns true if a square has arrived or gone.
func update(p: Vector2) -> bool:
	var news := false
	_here = p
	for t in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[t][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[t][0])
			lands[t] = _jobs[t][1][0]
			_jobs.erase(t)
			news = true
	for t in lands.keys():
		if not box(t).grow(FAR).has_point(p):
			lands.erase(t)
			news = true
	for t in _around(p, NEAR):
		if not lands.has(t) and not _jobs.has(t) and _jobs.size() < 3:
			var holder := [null]
			_jobs[t] = [WorkerThreadPool.add_task(func(): holder[0] = _read(t)), holder]
	return news


## Whether all squares under a box are there.
func ready(b: Rect2) -> bool:
	var all := OsmLand.limit()
	if not all.encloses(b):            # beyond the edge the fields of the last square go on: wait for it if it is on its way
		var t := _tile(b.get_center().clamp(all.position + Vector2.ONE, all.end - Vector2.ONE))
		if not lands.has(t) and box(t).grow(NEAR).has_point(_here):
			return false
	return _around(b.get_center(), b.size.x / 2.0 + 1.0).all(func(t): return lands.has(t))


func is_idle() -> bool:
	return _jobs.is_empty()


func all() -> Array[OsmLand]:
	var out: Array[OsmLand] = []
	for l in lands.values():
		if l:
			out.append(l)
	return out


func stop() -> void:
	for t in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[t][0])
	_jobs.clear()
	lands.clear()


func _around(p: Vector2, reach: float) -> Array:
	var list := []
	var a := _tile(p + Vector2(-reach, reach))
	var b := _tile(p + Vector2(reach, -reach))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			list.append(Vector2i(x, y))
	list.sort_custom(func(s, t): return box(s).get_center().distance_squared_to(p) < box(t).get_center().distance_squared_to(p))
	return list


func _tile(p: Vector2) -> Vector2i:
	var lat := Streets.LAT - rad_to_deg(p.y / 6371000.0)
	var lon := Streets.LON + rad_to_deg(p.x / (6371000.0 * cos(deg_to_rad(Streets.LAT))))
	return Vector2i(floori(lon / COL), floori(lat / ROW))


func _read(t: Vector2i) -> OsmLand:
	var bytes := FileAccess.get_file_as_bytes("%s/%d_%d.json.gz" % [DIR, t.y, t.x])
	if bytes.is_empty():
		return null
	var data: Variant = JSON.parse_string(bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var more := FileAccess.get_file_as_bytes("%s/%d_%d.ground.gz" % [DIR, t.y, t.x]) if FileAccess.file_exists("%s/%d_%d.ground.gz" % [DIR, t.y, t.x]) else PackedByteArray()
	var ground: Variant = {} if more.is_empty() else JSON.parse_string(more.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	return OsmLand.new(_plane, 0, 0, data.elements, Streets.shared(), box(t), ground if ground is Dictionary else {}) if data is Dictionary else null

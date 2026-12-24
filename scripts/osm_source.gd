class_name OsmSource extends Node
## Fetches the surroundings of a route from OpenStreetMap, 5 km at a time, just ahead of the rider.
## Uses the public Overpass server, and keeps every answer in user://osm so it is only asked once.

signal land_ready(land: OsmLand)

const SERVER := "https://overpass-api.de/api/interpreter"
const STRETCH := 1250              # route samples per request (5 km)
const REACH := 250                 # metres to each side
const CACHE := "user://osm"
const ATTRIBUTION := "Map data © OpenStreetMap contributors"

var status := ATTRIBUTION
var route: Route
var _done := {}                    # stretch -> true once asked for
var _http := HTTPRequest.new()
var _busy := -1                    # stretch being downloaded
var _tries := 0
var _wait := 0.0
var _job := []                     # [task id, holder, route]


func _ready() -> void:
	_http.timeout = 90.0
	_http.accept_gzip = true
	_http.request_completed.connect(_answered)
	add_child(_http)


func start(r: Route) -> void:
	stop()
	route = r
	status = ATTRIBUTION


func stop() -> void:
	_http.cancel_request()
	if not _job.is_empty():
		WorkerThreadPool.wait_for_task_completion(_job[0])
		_job = []
	route = null
	_done.clear()
	_busy = -1
	_tries = 0
	_wait = 0.0


func _exit_tree() -> void:
	stop()


func is_idle() -> bool:
	return _busy < 0 and _job.is_empty()


## Call every frame with the rider's distance.
func update(d: float, dt: float) -> void:
	if route == null:
		return
	if not _job.is_empty():
		if not WorkerThreadPool.is_task_completed(_job[0]):
			return
		WorkerThreadPool.wait_for_task_completion(_job[0])
		var land: OsmLand = _job[1][0]
		var stretch: int = _job[2]
		_job = []
		_busy = -1
		if land == null:           # broken file: forget it and ask again
			DirAccess.remove_absolute(_file(stretch))
			_retry(stretch, "Map data was damaged")
		else:
			_tries = 0
			status = ATTRIBUTION
			land_ready.emit(land)
		return
	_wait -= dt
	if _busy >= 0 or _wait > 0.0:
		return
	var here := int(d / Route.STEP) / STRETCH
	for k in [here, here + 1]:
		if k * STRETCH < route.pts.size() - 1 and not _done.has(k):
			_done[k] = true
			_fetch(k)
			return


func _span(k: int) -> Vector2i:
	return Vector2i(k * STRETCH, mini((k + 1) * STRETCH, route.pts.size() - 1))


func _file(k: int) -> String:
	return "%s/%s.json.gz" % [CACHE, query(route, _span(k).x, _span(k).y).md5_text()]


func _fetch(k: int) -> void:
	_busy = k
	if FileAccess.file_exists(_file(k)):
		_read(k)
		return
	status = Lang.t("Loading the map …") + "   " + Lang.t(ATTRIBUTION)
	var body := "data=" + query(route, _span(k).x, _span(k).y).uri_encode()
	if _http.request(SERVER, ["Content-Type: application/x-www-form-urlencoded", "User-Agent: cycling-game"], HTTPClient.METHOD_POST, body) != OK:
		_retry(k, "No connection")


func _answered(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if route == null or _busy < 0:
		return
	var k := _busy
	# the server reports running out of time inside an otherwise good answer
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.slice(-400).get_string_from_utf8().contains("runtime error"):
		_retry(k, "The map server is busy" if code in [429, 502, 503, 504, 200] else "The map could not be loaded (%d)" % (code if code > 0 else result))
		return
	DirAccess.make_dir_recursive_absolute(CACHE)
	var f := FileAccess.open_compressed(_file(k), FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	if f == null:
		_retry(k, "The map could not be saved")
		return
	f.store_buffer(body)
	f.close()
	_read(k)


func _retry(k: int, why: String) -> void:
	_busy = -1
	_tries += 1
	_wait = minf(5.0 * pow(2.0, _tries - 1), 120.0)   # growing pauses, as the server asks for
	if _tries <= 8:
		_done.erase(k)
		status = Lang.t("%s, trying again …", why)
	else:
		status = why + ". This part stays plain."
		_tries = 0


func _read(k: int) -> void:
	var holder := [null]
	var r := route
	var span := _span(k)
	var path := _file(k)
	_job = [WorkerThreadPool.add_task(func(): holder[0] = OsmSource.load_land(r, span.x, span.y, path)), holder, k]


static func load_land(r: Route, a: int, b: int, path: String) -> OsmLand:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_GZIP)
	if f == null:
		return null
	var data: Variant = JSON.parse_string(f.get_buffer(f.get_length()).get_string_from_utf8())
	if not data is Dictionary or not data.get("elements") is Array:
		return null
	return OsmLand.new(r, a, b, data.elements)


## What to ask for: things near the line, and the large areas the line lies in.
static func query(r: Route, a: int, b: int) -> String:
	var line := PackedStringArray()
	var inside := ""
	var places := ""
	for i in range(a, b + 1, 25):  # a point every 100 m
		line.append(_ll(r, i))
		if (i - a) % 250 == 0:
			inside += "is_in(%s);" % _ll(r, i)
	for i in range(a, b + 1, 50):  # which district, every 200 m
		places += "is_in(%s)->.p;make spot i=%d->.m;.m out;area.p[boundary=administrative][admin_level~\"^([6-9]|10)$\"];out tags;" % [_ll(r, i), i]
	line.append(_ll(r, b))
	var near := "(around:%d,%s)" % [REACH, ",".join(line)]
	var q := "[out:json][timeout:60];%s(%s)->.in;(" % [places, inside]
	for tag in ["building", "highway", "landuse", "natural", "leisure", "waterway", "\"railway\"~\"^(rail|light_rail|tram|narrow_gauge)$\"", "\"barrier\"~\"^(hedge|wall|fence|city_wall|retaining_wall)$\""]:
		q += "way%s[%s];" % [near, tag]
	for tag in ["building", "landuse", "natural", "leisure", "waterway"]:
		q += "relation%s[type=multipolygon][%s];" % [near, tag]
	for tag in ["landuse", "natural"]:
		q += "way(pivot.in)[%s];relation(pivot.in)[type=multipolygon][%s];" % [tag, tag]
	return q + "node%s[natural=tree];node%s[highway~\"^(street_lamp|bus_stop)$\"];node%s[railway=tram_stop];);out geom qt;" % [near, near, near]


static func _ll(r: Route, i: int) -> String:
	var p := r.lat_lon(i * Route.STEP)
	return "%.5f,%.5f" % [p.x, p.y]

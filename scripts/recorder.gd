class_name Recorder extends RefCounted
## Collects one row per second and writes the ride as CSV, and as FIT for other programs. While riding, the rows also go to
## user://rides/unfinished every few seconds, so that a crash or a power cut costs next to nothing: see left_over() and take_up().

const HEADER := "time_s,distance_m,power_w,cadence_rpm,heart_rate_bpm,speed_kmh,gradient_pct,elevation_m,lat,lon"

var rows: PackedStringArray = []
var seconds := 0.0
var work := 0.0              # joules
const UNFINISHED := "user://rides/unfinished"
const EVERY := 8                    # seconds between two writes

var base := 0.0                     # metres from before, when a ride goes on after a crash at another starting point
var file := ""                      # name of the saved CSV
var failed := false                 # it could not be written: the disk is full, or no longer there
var _written := 0                   # rows that are in the unfinished file
var _heart_sum := 0.0
var _heart_time := 0.0
var real := true             # measured power, all the time
var points := []             # the same numbers for Fit.pack
var track := PackedFloat32Array()     # distance at every full second
var began := int(Time.get_unix_time_from_system())
var _started := Time.get_datetime_string_from_system().replace(":", "-")


func add(dt: float, engine: RideEngine, route: Route, sensors: Sensors) -> void:
	if int(seconds) >= rows.size():
		var at := minf(engine.distance, route.length)
		var ll := route.lat_lon(at)
		var d := at + base
		track.append(d)
		points.append([int(seconds), d, roundi(sensors.power), roundi(sensors.cadence), roundi(sensors.heart), engine.speed, route.grade_at(at), route.ele_at(at), ll.x, ll.y])
		rows.append("%d,%.1f,%d,%d,%s,%.2f,%.2f,%.1f,%.6f,%.6f" % [int(seconds), d, roundi(sensors.power), roundi(sensors.cadence),
			str(roundi(sensors.heart)) if sensors.heart > 0 else "", engine.speed * 3.6, route.grade_at(at) * 100, route.ele_at(at), ll.x, ll.y])
	seconds += dt
	real = real and sensors.sources.power != "sim"
	work += sensors.power * dt
	if sensors.heart > 0:
		_heart_sum += sensors.heart * dt
		_heart_time += dt


func mean_power() -> float:
	return work / maxf(seconds, 0.001)


func mean_heart() -> float:
	return _heart_sum / maxf(_heart_time, 0.001)


func metres() -> float:
	return track[-1] if not track.is_empty() else 0.0


func due() -> bool:
	return rows.size() >= 10 and rows.size() - _written >= EVERY


## Writes what is new since the last time, and `about`: what is needed to go on with this ride.
func keep_safe(about: Dictionary) -> void:
	if rows.size() < 10 or rows.size() == _written: return
	DirAccess.make_dir_recursive_absolute(UNFINISHED)
	var path := UNFINISHED + "/ride.csv"
	var f := FileAccess.open(path, FileAccess.WRITE if _written == 0 else FileAccess.READ_WRITE)
	if f == null: return
	if _written == 0: f.store_line(HEADER)
	else: f.seek_end()
	for i in range(_written, rows.size()): f.store_line(rows[i])
	f.flush()
	var well := f.get_error() == OK
	f.close()
	_written = rows.size() if well else 0          # all of it again next time
	if not well: return
	about.merge({began = began, name = _started, seconds = seconds, work = work, real = real, base = base})
	var note := FileAccess.open(UNFINISHED + "/about.new", FileAccess.WRITE)
	if note == null: return
	note.store_string(var_to_str(about))
	note.close()
	DirAccess.rename_absolute(UNFINISHED + "/about.new", UNFINISHED + "/about.txt")


static func forget() -> void:
	for f: String in ["ride.csv", "about.txt", "about.new"]:
		if FileAccess.file_exists(UNFINISHED + "/" + f): DirAccess.remove_absolute(UNFINISHED + "/" + f)


## What a ride that was cut off has left behind, {} if there is nothing.
static func left_over() -> Dictionary:
	if not FileAccess.file_exists(UNFINISHED + "/about.txt") or not FileAccess.file_exists(UNFINISHED + "/ride.csv"): return {}
	var about: Variant = str_to_var(FileAccess.get_file_as_string(UNFINISHED + "/about.txt"))
	if about is not Dictionary: return {}
	const NEEDED := {began = 0, name = "", rider = "", route = "", km = 0, effort = "", distance = 0.0, place = "", metres = 0.0, seconds = 0.0, plan = "", index = 0, gone = 0.0, elapsed = 0.0, hit = 0.0, ease = 1.0, turned = 0, drinks = 0}
	for k: String in NEEDED:
		if (about.get(k) is not String) if NEEDED[k] is String else (about.get(k) is not int and about.get(k) is not float): return {}
		about[k] = Keep.fit(about[k], NEEDED[k])
	return about


## The recorder of that ride, ready to go on.
static func take_up(about: Dictionary) -> Recorder:
	var r := Recorder.new()
	r.points = Logbook.read("unfinished/ride.csv")
	for p: Array in r.points:
		r.track.append(p[1])
		r.rows.append("%d,%.1f,%d,%d,%s,%.2f,%.2f,%.1f,%.6f,%.6f" % [p[0], p[1], p[2], p[3], str(p[4]) if p[4] > 0 else "", p[5] * 3.6, p[6] * 100, p[7], p[8], p[9]])
		r.work += p[2]
		if p[4] > 0:
			r._heart_sum += p[4]
			r._heart_time += 1.0
	r.seconds = r.rows.size()
	r.began = about.began
	r._started = str(about.name).validate_filename()
	r.real = about.get("real", false)
	r._written = r.rows.size()
	return r


## Returns the full path, or "" if there was nothing worth saving.
func save() -> String:
	if rows.size() < 10:
		return ""
	DirAccess.make_dir_recursive_absolute("user://rides")
	file = _started + ".csv"
	var path := "user://rides/" + file
	failed = not Keep.fill(path, (HEADER + "\n" + "\n".join(rows) + "\n").to_utf8_buffer())
	if failed:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		return ""
	DirAccess.make_dir_recursive_absolute("user://rides/fit")
	Keep.fill("user://rides/fit/%s.fit" % _started, Fit.pack(points, began, {seconds = seconds, metres = track[-1], joules = work}))
	forget()
	return ProjectSettings.globalize_path(path)

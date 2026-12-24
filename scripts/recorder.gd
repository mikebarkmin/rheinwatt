class_name Recorder extends RefCounted
## Collects one row per second and writes the ride as CSV, and as FIT for other programs.

const HEADER := "time_s,distance_m,power_w,cadence_rpm,heart_rate_bpm,speed_kmh,gradient_pct,elevation_m,lat,lon"

var rows: PackedStringArray = []
var seconds := 0.0
var work := 0.0              # joules
var _heart_sum := 0.0
var _heart_time := 0.0
var real := true             # measured power, all the time
var points := []             # the same numbers for Fit.pack
var track := PackedFloat32Array()     # distance at every full second
var began := int(Time.get_unix_time_from_system())
var _started := Time.get_datetime_string_from_system().replace(":", "-")


func add(dt: float, engine: RideEngine, route: Route, sensors: Sensors) -> void:
	if int(seconds) >= rows.size():
		var d := minf(engine.distance, route.length)
		var ll := route.lat_lon(d)
		track.append(d)
		points.append([int(seconds), d, roundi(sensors.power), roundi(sensors.cadence), roundi(sensors.heart), engine.speed, route.grade_at(d), route.ele_at(d), ll.x, ll.y])
		rows.append("%d,%.1f,%d,%d,%s,%.2f,%.2f,%.1f,%.6f,%.6f" % [int(seconds), d, roundi(sensors.power), roundi(sensors.cadence),
			str(roundi(sensors.heart)) if sensors.heart > 0 else "", engine.speed * 3.6, route.grade_at(d) * 100, route.ele_at(d), ll.x, ll.y])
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


## Returns the full path, or "" if there was nothing worth saving.
func save() -> String:
	if rows.size() < 10:
		return ""
	DirAccess.make_dir_recursive_absolute("user://rides")
	var path := "user://rides/%s.csv" % _started
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(HEADER + "\n" + "\n".join(rows) + "\n")
	f.close()
	DirAccess.make_dir_recursive_absolute("user://rides/fit")
	var fit := FileAccess.open("user://rides/fit/%s.fit" % _started, FileAccess.WRITE)
	if fit:
		fit.store_buffer(Fit.pack(points, began, {seconds = seconds, metres = track[-1], joules = work}))
	return ProjectSettings.globalize_path(path)

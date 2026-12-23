class_name Recorder extends RefCounted
## Collects one row per second and writes the ride as CSV.

const HEADER := "time_s,distance_m,power_w,cadence_rpm,heart_rate_bpm,speed_kmh,gradient_pct,elevation_m,lat,lon"

var rows: PackedStringArray = []
var seconds := 0.0
var work := 0.0              # joules
var _heart_sum := 0.0
var _heart_time := 0.0
var _started := Time.get_datetime_string_from_system().replace(":", "-")


func add(dt: float, engine: RideEngine, route: Route, sensors: Sensors) -> void:
	if int(seconds) >= rows.size():
		var d := minf(engine.distance, route.length)
		var ll := route.lat_lon(d)
		rows.append("%d,%.1f,%d,%d,%s,%.2f,%.2f,%.1f,%.6f,%.6f" % [int(seconds), d, roundi(sensors.power), roundi(sensors.cadence),
			str(roundi(sensors.heart)) if sensors.heart > 0 else "", engine.speed * 3.6, route.grade_at(d) * 100, route.ele_at(d), ll.x, ll.y])
	seconds += dt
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
	return ProjectSettings.globalize_path(path)

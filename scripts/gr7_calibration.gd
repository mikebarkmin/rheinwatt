extends RefCounted
## Shared across riders. Keep recent stable external-meter samples per bike and 5 rpm bin.
var path: String
var curves := ConfigFile.new()
var bike := ""
var level := 0
var rpm := 0.0
var since := 0.0
var samples: Array[float] = []
var last_sample := -INF


func _init(file := "user://gr7_calibration.cfg") -> void:
	path = file
	curves.load(path)


func reset() -> void:
	level = 0
	samples.clear()
	last_sample = -INF


func observe(s: Sensors) -> void:
	if not s.gr7 or s.bike_id.is_empty() \
			or s.resistance < 1 or s.resistance > 11 or s.power <= 0 or s.cadence <= 0 or not s.fresh_for_calibration():
		reset()
		return
	var now := s._seen.power as float
	if now <= last_sample:
		return
	if bike != s.bike_id or level != s.resistance or absf(rpm - s.cadence) > 2.0 or now - last_sample > 2.0:
		reset()
		bike = s.bike_id
		level = s.resistance
		rpm = s.cadence
		since = now
	last_sample = now
	samples.append(s.power)
	if now - since < 5.0 or samples.size() < 4:
		return
	samples.sort()
	var watts := samples[samples.size() / 2]
	var key := "%d_%d" % [level, roundi(rpm / 5.0) * 5]
	var history: Array = curves.get_value(bike, key, [])
	history.append(watts)
	if history.size() > 31:
		history.pop_front()
	curves.set_value(bike, key, history)
	if curves.save(path) != OK:
		push_warning("Could not save GR7 calibration")
	reset()
	last_sample = now

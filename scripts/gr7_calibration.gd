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


## The resistance level that comes nearest to a power at a cadence, from what this bike has shown so far: [level, watts], or [] when it
## has not shown enough. Between two cadences the power is read off the line through them.
func suggest(which: String, watts: float, cadence: float) -> Array:
	var points := {}
	for key in curves.get_section_keys(which) if which != "" and curves.has_section(which) else PackedStringArray():
		var history: Array = curves.get_value(which, key).duplicate()
		history.sort()
		if not history.is_empty(): points.get_or_add(key.get_slice("_", 0).to_int(), []).append(Vector2(key.get_slice("_", 1).to_float(), history[history.size() / 2]))
	var best := []
	for l: int in points:
		var low := Vector2(-INF, 0)
		var high := Vector2(INF, 0)
		for p: Vector2 in points[l]:
			if p.x <= cadence and p.x > low.x: low = p
			if p.x >= cadence and p.x < high.x: high = p
		var w := 0.0
		if low.x > -INF and high.x < INF and high.x - low.x <= 20.0:
			w = low.y if high.x == low.x else lerpf(low.y, high.y, (cadence - low.x) / (high.x - low.x))
		else:
			var near := low if cadence - low.x < high.x - cadence else high
			if absf(near.x - cadence) > 8.0: continue
			w = near.y * cadence / near.x
		if best.is_empty() or absf(w - watts) < absf(best[1] - watts): best = [l, w]
	return best if not best.is_empty() and absf(best[1] - watts) < maxf(0.15 * watts, 15.0) else []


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

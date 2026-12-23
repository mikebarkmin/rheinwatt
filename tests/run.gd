extends SceneTree
## godot --headless --path . -s tests/run.gd
const RouteScript := preload("res://scripts/route.gd")
const Engine_ := preload("res://scripts/ride_engine.gd")
var failed := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1


## Straight north for `metres`; height(d) gives the elevation.
func straight(metres: float, height: Callable) -> Array:
	var t := []
	for i in int(metres / 10.0) + 1:
		t.append([50.0 + rad_to_deg(i * 10.0 / 6371000.0), 8.0, height.call(i * 10.0)])
	return t


func steady(power: float, grade: float, seconds := 400.0) -> RefCounted:
	var e = Engine_.new()
	for i in int(seconds * 60): e.step(power, grade, 1.0 / 60.0)
	return e


func _init() -> void:
	# --- route
	var r = RouteScript.new()
	check(r.build(straight(2000, func(d): return 100 + d * 0.05)) == "", "builds a straight track")
	check(absf(r.length - 2000) < 10, "length is 2 km (%.0f m)" % r.length)
	check(absf(r.grade_at(1000) - 0.05) < 0.002, "gradient is 5 %% (%.2f %%)" % (r.grade_at(1000) * 100))
	check(absf(r.ascent - 100) < 3, "ascent is 100 m (%.1f m)" % r.ascent)
	check(r.at(500).z < -490 and absf(r.at(500, 1.5).x - 1.5) < 0.01, "north is -z and the lane is on the right")
	check(absf(r.lat_lon(1000).x - (50.0 + rad_to_deg(1000 / 6371000.0))) < 1e-5, "converts back to latitude")

	var track := []                       # north along the 6.8 meridian and over the edge of the city map
	for i in 1500:
		track.append([51.28 + i * 0.0001, 6.80, 40.0])
	r = RouteScript.new()
	check(r.build(track) == "" and r.in_city and r.warning.contains("leaves the city map") and absf(r.length - (51.362 - 51.28) * 111195.0) < 60.0, "a ride that leaves the city keeps its part inside (%.0f m)" % r.length)

	seed(1)
	r = RouteScript.new()
	r.build(straight(3000, func(_d): return 100 + randf_range(-1.5, 1.5)))
	var worst := 0.0
	for g in r.grade: worst = maxf(worst, absf(g))
	check(worst < 0.035, "smooths noisy elevation (worst %.1f %%)" % (worst * 100))

	r = RouteScript.new()
	r.build(straight(1000, func(_d): return NAN))
	check(r.warning != "" and r.max_ele == r.min_ele, "missing elevation gives a flat ride and a warning")
	r = RouteScript.new()
	r.build(straight(1000, func(d): return NAN if d < 300 else 250.0))
	check(absf(r.min_ele - 250) < 0.01, "a gap at the start is filled from the first known height")
	check(RouteScript.new().build([]) != "", "rejects an empty track")
	check(RouteScript.new().build(straight(20, func(_d): return 0.0)) != "", "rejects a 20 m track")
	check(RouteScript.new().load_gpx("res://project.godot") != "", "rejects a file that is not GPX")

	var out := straight(2000, func(d): return 100 + d * 0.04)
	var back := straight(2000, func(d): return 104 + d * 0.04)   # same road, 4 m barometer drift
	back.reverse()
	r = RouteScript.new()
	r.build(out + back)
	check(absf(r.ele_at(1000) - r.ele_at(r.length - 1000)) < 0.5, "out and back share one height")

	for f in DirAccess.get_files_at("res://routes"):
		if f.ends_with(".gpx"):
			r = RouteScript.new()
			check(r.load_gpx("res://routes/" + f) == "", "loads %s (%.1f km, %.0f m up)" % [f, r.length / 1000, r.ascent])

	# --- physics
	var flat := steady(200, 0.0)
	var up := steady(200, 0.08)
	var down := steady(200, -0.03)
	check(flat.speed * 3.6 > 30 and flat.speed * 3.6 < 38, "200 W on the flat is realistic (%.1f km/h)" % (flat.speed * 3.6))
	check(up.speed * 3.6 > 8 and up.speed * 3.6 < 12, "200 W at 8 %% is realistic (%.1f km/h)" % (up.speed * 3.6))
	check(up.distance < flat.distance and flat.distance < down.distance, "equal power: uphill < flat < downhill")
	check(steady(0, 0.05).speed == 0.0, "no power uphill stands still, never rolls back")
	check(steady(0, -0.05).speed > 5.0, "no power downhill starts rolling")
	check(steady(0, -0.20).speed <= Engine_.MAX_SPEED, "downhill speed is capped")
	check(is_finite(steady(2000, 0.2, 5).speed), "sprint from standstill stays finite")
	var c = steady(250, 0.0)
	for i in 60 * 300: c.step(0, 0, 1.0 / 60)
	check(c.speed < 0.1, "coasting on the flat comes to a stop")

	print("\n%s" % ("ALL PASSED" if failed == 0 else "%d FAILED" % failed))
	quit(1 if failed else 0)

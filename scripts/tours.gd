class_name Tours extends RefCounted
## Loops over the city map in several lengths (city/map/tours.json, made by tools/build_tours.py), and how hard to ride a
## route: lay() spreads easy and hard pieces over it, the hard ones on climbs and where the road runs straight.

const FILE := "res://city/map/tours.json"
const PATH := "tour:"              # + id, stands for a file name in the list of routes
## how hard: [name, what it is, share of the FTP on the flat, on climbs, name and power of the hard pieces, their seconds, how many an hour]
const EFFORTS := {
	"easy": ["Easy", "Relaxed all the way, a little more uphill", .58, .68, "", 0.0, 0, 0.0],
	"steady": ["Steady", "A pace at which you can still talk, climbs with some pressure", .68, .82, "", 0.0, 0, 0.0],
	"brisk": ["Brisk", "Long pieces at 88 % of your FTP, easy in between", .62, .80, "Tempo", .88, 420, 3.6],
	"hard": ["Hard", "Short pieces above your FTP, on the climbs if there are any", .58, .75, "Hard", 1.08, 165, 5.5],
}

const EVEN := 0.65                 # share of the FTP for the time of a ride without an effort

static var _all := {}


static func all() -> Dictionary:
	if _all.is_empty() and FileAccess.file_exists(FILE): _all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all


static func lengths(id: String) -> Array:
	var out: Array = all()[id].km.keys().map(func(k: String) -> int: return k.to_int())
	out.sort()
	return out


## The length on offer that is closest.
static func closest(id: String, km: int) -> int:
	var best := 0
	for k: int in lengths(id): if best == 0 or absi(k - km) < absi(best - km): best = k
	return best


static func load_tour(id: String, km: int) -> Route:
	var t: Dictionary = all()[id].km[str(km)]
	var line: Array = t.line
	var points := []
	var p := Vector2.ZERO
	for i in range(0, line.size(), 2):
		p += Vector2(line[i], line[i + 1]) / 10.0
		var to: Vector2 = Streets.place_of(p)
		points.append([to.x, to.y, NAN])
	var r := Route.new()
	r.name = "%s %d km" % [all()[id].name, km]
	return r if r.build(points) == "" else null


## Speed at which a power balances a grade.
static func pace(watts: float, grade: float, mass: float) -> float:
	var low := 0.5
	var high := RideEngine.MAX_SPEED
	for i in 18:
		var v := (low + high) / 2.0
		if (mass * RideEngine.G * (sin(atan(grade)) + RideEngine.CRR) + 0.5 * RideEngine.AIR * RideEngine.CDA * v * v) * v > watts * RideEngine.EFFICIENCY: high = v
		else: low = v
	return minf(low, 13.0)


## Seconds from a to b with a share of the FTP.
static func seconds(route: Route, a: float, b: float, watts: float, mass: float) -> float:
	var sum := 0.0
	var d := a
	while d < b:
		var step := minf(100.0, b - d)
		sum += step / pace(watts, route.mean_grade(d, d + step), mass)
		d += step
	return sum


## Seconds for the whole route, ridden by calculation the way the game rides it: gradient, bends and loose ground included.
## With an effort from EFFORTS its powers, without one an even share of the FTP. kit: the bicycle, see RiderKit.
static func time(route: Route, effort: String, ftp: float, mass: float, kit := {}) -> float:
	const DT := 0.5
	var steps := lay(route, effort, ftp, mass) if effort != "" else []
	var e := RideEngine.new()
	e.mass = mass
	e.air = kit.get("air", 1.0)
	var end := route.length - 6.0
	var t := 0.0
	var i := 0
	while e.distance < end and t < 360000.0:
		while i < steps.size() - 1 and e.distance >= steps[i][5].end: i += 1
		var share: float = EVEN if steps.is_empty() else (steps[i][2] + steps[i][3]) / 2.0
		if route.track:
			var made := route.track.surface[mini(int(e.distance / Route.STEP), route.track.surface.size() - 1)]
			e.crr = RideEngine.CRR + RideEngine.ROUGH[clampi(made, 0, 2)] * float(kit.get("rough", 1.0))
		e.limit = route.bend_limit(e.distance, e.speed)
		e.step(share * ftp, route.grade_at(e.distance), DT)
		t += DT
	return t


## Steps for a Workout, each with the distance where it ends: [name, seconds, from, to, "2/5", {end = metres}].
static func lay(route: Route, effort: String, ftp: float, mass: float) -> Array:
	var e: Array = EFFORTS[effort]
	var end := route.length - 6.0
	var warm := minf(end * 0.12, 3000.0)
	var cool := end - minf(end * 0.07, 1500.0)
	var marks := []                              # [from, to, name, share, number]
	if e[4] != "":
		var middle := seconds(route, warm, cool, e[2] * ftp, mass)
		var count := maxi(roundi(middle / 3600.0 * e[7]), 1)
		var slot := (cool - warm) / count
		for i in count:
			var from := warm + i * slot
			var long := minf(e[6] * pace(e[5] * ftp, 0.0, mass), slot * 0.62)
			var best := from
			var top := -INF
			var a := from
			while a + long <= from + slot * 0.88:
				var good := clampf(route.mean_grade(a, a + long), -0.05, 0.06) * 100.0 - _bends(route, a, a + long) * 0.5
				if good > top:
					top = good
					best = a
				a += 50.0
			var reach := long                     # a climb takes longer: cut it to the time it should take
			while reach > 150.0 and seconds(route, best, best + reach, e[5] * ftp, mass) > e[6] * 1.25: reach -= 50.0
			marks.append([best, best + reach, e[4], e[5], "%d/%d" % [i + 1, count]])
	var out := []
	_add(out, route, 0.0, warm, "Warm up", .48, e[2], "", ftp, mass)
	var at := warm
	for m: Array in marks + [[cool, cool, "", 0.0, ""]]:
		_ride(out, route, at, m[0], e, ftp, mass)
		if m[1] > m[0]: _add(out, route, m[0], m[1], m[2], m[3], m[3], m[4], ftp, mass)
		at = m[1]
	_add(out, route, cool, end, "Cool down", minf(e[2], .58), .42, "", ftp, mass)
	return out


static func _add(out: Array, route: Route, a: float, b: float, name: String, from: float, to: float, tag: String, ftp: float, mass: float) -> void:
	if b - a > 1.0 and not out.is_empty() and out[-1][0] == name and out[-1][4] == tag and out[-1][3] == from:
		out[-1][1] += seconds(route, a, b, (from + to) / 2.0 * ftp, mass)
		out[-1][5].end = b
	elif b - a > 1.0: out.append([name, maxf(seconds(route, a, b, (from + to) / 2.0 * ftp, mass), 1.0), from, to, tag, {end = b}])


## The way between two hard pieces, with its climbs.
static func _ride(out: Array, route: Route, a: float, b: float, e: Array, ftp: float, mass: float) -> void:
	var word: String = "Steady" if e[2] >= 0.66 else "Easy"
	var from := a
	var d := a
	while d + 250.0 < b:
		if route.mean_grade(d, d + 250.0) < 0.025:
			d += 50.0
			continue
		var top := d + 250.0
		while top + 50.0 < b and route.mean_grade(top, top + 100.0) > 0.012: top += 50.0
		if d - from < 200.0: d = from                # no short bits
		if b - top < 200.0: top = b
		_add(out, route, from, d, word, e[2], e[2], "", ftp, mass)
		_add(out, route, d, top, "Climb", e[3], e[3], "", ftp, mass)
		from = top
		d = top
	_add(out, route, from, b, word, e[2], e[2], "", ftp, mass)


## Sharp corners between a and b.
static func _bends(route: Route, a: float, b: float) -> int:
	var n := 0
	var d := a
	while d < b:
		if route.bend_limit(d, 9.0) < 7.0: n += 1
		d += 24.0
	return n

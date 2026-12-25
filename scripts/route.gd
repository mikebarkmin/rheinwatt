class_name Route extends RefCounted
## A GPX track turned into an evenly spaced, smoothed 3D road.
## World axes: x = east, y = elevation, z = south. Distances in metres.

const STEP := 4.0            # spacing of the samples
const CELL := 48.0           # size of the lookup grid cells
const MAX_GRADE := 0.20      # steeper than this is almost always GPS noise

var name := "Route"
var warning := ""            # something the rider should know, e.g. missing elevation
var pts := PackedVector2Array()
var ele := PackedFloat32Array()
var grade := PackedFloat32Array()
var side := PackedVector2Array()   # unit vector to the right of travel
var length := 0.0
var ascent := 0.0
var min_ele := 0.0
var max_ele := 0.0
var cells := {}                    # Vector2i -> PackedInt32Array of sample indices
var track: Track = null            # inside the city map: what the streets below are like
var in_city := false
var origin := Vector2.ZERO         # floating origin; at() is relative to it
var _lat0 := 0.0
var _lon0 := 0.0


## Loads a GPX file. Returns "" on success, otherwise a message for the user.
func load_gpx(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "Could not open the file."
	name = path.get_file().get_basename().replace("_", " ").capitalize()
	return build(read_gpx(path))


## The points of a GPX file as [lat, lon, elevation or NAN], [] if there are none.
static func read_gpx(path: String) -> Array:
	var xml := XMLParser.new()
	if xml.open(path) != OK:
		return []
	var tracks := {"trkpt": [], "rtept": []}
	var kind := ""
	var in_ele := false
	while xml.read() == OK:
		match xml.get_node_type():
			XMLParser.NODE_ELEMENT:
				var tag := xml.get_node_name().get_slice(":", xml.get_node_name().get_slice_count(":") - 1)
				if tracks.has(tag):
					var lat := xml.get_named_attribute_value_safe("lat")
					var lon := xml.get_named_attribute_value_safe("lon")
					if not lat.is_valid_float() or not lon.is_valid_float():
						continue
					if not absf(lat.to_float()) <= 85.0 or not absf(lon.to_float()) <= 180.0:      # also what is no number
						continue
					tracks[tag].append([lat.to_float(), lon.to_float(), NAN])
					kind = "" if xml.is_empty() else tag
				in_ele = tag == "ele" and kind != ""
			XMLParser.NODE_TEXT:
				var text := xml.get_node_data().strip_edges()
				if in_ele and text.is_valid_float() and absf(text.to_float()) < 9000.0:
					tracks[kind][-1][2] = text.to_float()
			XMLParser.NODE_ELEMENT_END:
				in_ele = false
				if tracks.has(xml.get_node_name()):
					kind = ""
	return tracks["trkpt"] if tracks["trkpt"].size() > 1 else tracks["rtept"]


## Builds the road from [lat, lon, elevation or NAN] triples.
func build(track: Array) -> String:
	track = _without_strays(track)
	if track.size() < 2:
		return "This file has no track with at least two points."
	var cut := _part_in_city(track)
	if track.size() < 2: return "This track is too short to ride (under 30 m)."
	_lat0 = track[0][0]
	_lon0 = track[0][1]
	var net: Streets = null
	if track.all(func(p): return Streets.covers(p[0], p[1])):
		net = Streets.shared()
	if net:                          # everything in the city shares one set of coordinates
		in_city = true
		_lat0 = Streets.LAT
		_lon0 = Streets.LON
	var flat := PackedVector2Array()
	var heights := PackedFloat32Array()
	var known := 0
	var last_known := NAN
	for p in track:
		if not is_nan(p[2]):
			known += 1
			if is_nan(last_known):   # fill the gap before the first known height
				for i in heights.size():
					heights[i] = p[2]
			last_known = p[2]
		var v := _project(p[0], p[1])
		if flat.size() > 0 and v.distance_to(flat[-1]) < 1.0:
			continue                 # standing still
		flat.append(v)
		heights.append(0.0 if is_nan(last_known) else last_known)
	if cut != "":
		warning = cut
	elif net:
		pass                         # measured heights are better than any GPS
	elif known == 0:
		warning = "This file has no elevation, so the ride will be flat."
	elif known < track.size() * 0.9:
		warning = "Some elevation is missing and was filled in."

	_resample(flat, heights)
	if pts.size() < 8:
		return "This track is too short to ride (under 30 m)."
	pts = _smooth_points(_smooth_points(pts, 3), 2)
	_resample(pts, ele)              # smoothing shortens corners, so space evenly again
	if pts.size() < 8:
		return "This track is too short to ride (under 30 m)."
	if net:
		_drape(net)
	else:
		var none := PackedInt32Array()
		none.resize(pts.size())
		_add_loops(none)
	_index()
	ele = _smooth(_smooth(ele, 8), 6) if net == null else _smooth(ele, 1)      # in the city the wheels stay on the paving
	if net == null and _join_parallel_passes():
		ele = _smooth(_smooth(ele, 5), 4)
	_limit_grade()
	_measure()
	return ""


## A damaged number puts a point on the other side of the world: without the points that lie far away from both neighbours.
static func _without_strays(track: Array) -> Array:
	var far := func(a: Array, b: Array) -> bool: return maxf(absf(a[0] - b[0]), absf(a[1] - b[1]) * cos(deg_to_rad(a[0]))) > 0.5      # degrees, 55 km
	var out := []
	for i in track.size():
		if (i == 0 or far.call(track[i - 1], track[i])) and (i == track.size() - 1 or far.call(track[i], track[i + 1])): continue
		out.append(track[i])
	return out


## A ride that leaves the city map keeps its longest part inside, if that is most of the ride: the city is worth more
## than the last kilometres. Shortens the track and returns a note for the rider, or "" when nothing was cut.
func _part_in_city(track: Array) -> String:
	if Streets.shared() == null:
		return ""
	var best := Vector2i.ZERO
	var most := 0.0
	var total := 0.0
	var from := -1
	var far := 0.0
	for i in track.size():
		var step := Streets.project(track[i - 1][0], track[i - 1][1]).distance_to(Streets.project(track[i][0], track[i][1])) if i > 0 else 0.0
		total += step
		if not Streets.covers(track[i][0], track[i][1]):
			from = -1
			continue
		if from < 0:
			from = i
			far = 0.0
		else:
			far += step
		if far > most:
			most = far
			best = Vector2i(from, i + 1)
	if most < minf(total * 0.5, 8000.0) or best == Vector2i(0, track.size()):
		return ""
	track.assign(track.slice(best.x, best.y))
	return Lang.t("This ride leaves the city map. You get the %.1f of %.1f km inside it.", [most / 1000.0, total / 1000.0])


## Where a track turns back on the spot, the rider gets a loop to turn on. below: a number for each sample, kept in step.
func _add_loops(below: PackedInt32Array) -> PackedInt32Array:
	var i := pts.size() - 5
	while i > 4:
		var dir := pts[i - 1] - pts[i - 3]
		if dir.normalized().dot((pts[i + 3] - pts[i + 1]).normalized()) > -0.6 or pts[i - 3].distance_to(pts[i + 3]) > 9.0:
			i -= 1
			continue
		dir = dir.normalized()
		var right := Vector2(-dir.y, dir.x)
		var a := pts[i - 3]
		var b := pts[i + 3]
		var head := [pts.slice(0, i - 2), ele.slice(0, i - 2), below.slice(0, i - 2)]
		for k in range(1, 8):             # on the last metres of the way there, first a little to the right, then round to the left
			var t := k / 8.0
			head[0].append(a.lerp(b, t) + dir * 11.0 * sin(PI * t) + right * 3.6 * sin(TAU * t))
			head[1].append(ele[i])
			head[2].append(below[i])
		var n := i - 5
		pts = head[0] + pts.slice(i + 3)
		ele = head[1] + ele.slice(i + 3)
		below = head[2] + below.slice(i + 3)
		i = n
	for pass_nr in 40:                      # what is still a spike becomes a tight bend
		var sharp := false
		for k in range(1, pts.size() - 1):
			var most := 1.2 if track and below[k] >= 0 and track.net.has_flag(below[k], Streets.BRIDGE) else 0.75      # ramps do bend that much
			if absf((pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k])) > most:
				pts[k] = pts[k].lerp((pts[k - 1] + pts[k + 1]) / 2.0, 0.4)
				sharp = true
		if not sharp:
			break
	return below


## Which street the ride is on at each sample: [segment or -1, place along it 0..1]. GPS wanders by several metres, so the
## nearest line would keep changing between a street and the path beside it. This looks for the best chain over the
## whole ride instead: near the track, along streets one can ride, and from one to the next only where they meet.
func _follow_streets(net: Streets) -> Array:
	const REACH := 15.0
	const JUMP := 9.0                 # changing to a street that does not touch this one
	var all := []                     # per sample: [segment, place, cost up to here, best one before]
	for i in pts.size():
		var p := pts[i]
		var dir := (pts[mini(i + 2, pts.size() - 1)] - pts[maxi(i - 2, 0)]).normalized()
		var found := [[-1, 0.0, 5.5, 0]]
		for s in net.inside(Rect2(p, Vector2.ZERO).grow(REACH)):
			if net.kind[net.sway[s]] > 18 or net.has_flag(s, Streets.TUNNEL):
				continue
			var a := net.flat(net.sa[s])
			var ab := net.flat(net.sb[s]) - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			if d < REACH:
				d += 14.0 * (1.0 - absf(dir.dot(ab.normalized()))) + (0.0 if net.sride[s] == 1 else 9.0)
				found.append([s, t, d * d / 50.0, 0])
		if i > 0:
			var before: Array = all[-1]
			for x: Array in found:
				var best := INF
				for k in before.size():
					var cost: float = before[k][2]
					if cost < best:
						cost += _change(net, before[k][0], x[0], JUMP)
						if cost < best:
							best = cost
							x[3] = k
				x[2] += best
		all.append(found)
	var at := 0
	for k in all[-1].size():
		if all[-1][k][2] < all[-1][at][2]:
			at = k
	var out := []
	out.resize(pts.size())
	for i in range(pts.size() - 1, -1, -1):
		out[i] = [all[i][at][0], all[i][at][1]]
		at = all[i][at][3]
	return out


static func _change(net: Streets, a: int, b: int, jump: float) -> float:
	if a == b:
		return 0.0
	if a < 0 or b < 0:
		return 3.0
	if net.sway[a] == net.sway[b]:
		return 0.0
	for m: int in [net.sa[a], net.sb[a]]:
		for n: int in [net.sa[b], net.sb[b]]:
			if m == n or net.flat(m).distance_squared_to(net.flat(n)) < 9.0:
				return 0.3
	return jump


## Lays the route onto the measured streets, bridges and terrain.
func _drape(net: Streets) -> void:
	self.track = Track.new(net)
	var city: Variant = Streets.terrain()
	var seen := {}
	var move := PackedVector2Array()
	var below := PackedInt32Array()       # segment under each sample
	var decks := PackedByteArray()
	var hits := _follow_streets(net)
	for i in pts.size():
		var hit: Array = hits[i]
		below.append(hit[0])
		decks.append(1 if hit[0] >= 0 and net.has_flag(hit[0], Streets.BRIDGE) else 0)
		move.append(Vector2.ZERO)
		if hit[0] >= 0:
			ele[i] = lerpf(Paving.top(net, hit[0], net.sa[hit[0]]), Paving.top(net, hit[0], net.sb[hit[0]]), hit[1])
			move[i] = net.flat(net.sa[hit[0]]).lerp(net.flat(net.sb[hit[0]]), hit[1]) - pts[i]
		else:
			ele[i] = city.height(pts[i]) + 0.2 if city else (ele[i - 1] if i > 0 else 0.0)
	var line := pts.duplicate()       # the road is drawn around this line, so it has to be the middle of the street
	for i in pts.size():
		var sum := Vector2.ZERO
		for k in range(-4, 5):
			sum += move[clampi(i + k, 0, pts.size() - 1)] / 9.0
		var up := 0.0                 # on a bridge exactly in the middle: there are parapets, also inside the curve of a ramp
		for k in range(-4, 5):
			var j := clampi(i + k, 0, pts.size() - 1)
			up = maxf(up, decks[j] * (1.0 - absf(k) / 5.0))
		line[i] = (line[i] + sum).lerp(pts[i] + move[i], up)
	pts = _smooth_points(_smooth_points(line, 2), 2)
	for i in pts.size():              # GPS wobble goes, but the line stays on its street
		pts[i] = line[i] + (pts[i] - line[i]).limit_length(0.4 if decks[i] else 1.2)
	below = _add_loops(below)
	for i in pts.size():
		_seat(net, city, below, i)
	for i in pts.size():
		self.track.add(below[i], pts[i])
	self.track.finish(0, pts)
	for i in range(1, pts.size()):
		for s in net.inside(Rect2(pts[i], Vector2.ZERO).grow(3.5)):
			for n in [net.sa[s], net.sb[s]]:
				if not seen.has(n) and net.flat(n).distance_to(pts[i]) < 3.5:
					seen[n] = true
					self.track.cross(i, n, (pts[i] - pts[i - 1]).normalized())


## Puts a sample on the street that really lies below the finished line. Where there is none the ride goes across country, on the land.
func _seat(net: Streets, city: Variant, below: PackedInt32Array, i: int) -> void:
	if below[i] >= 0 and _beside(net, below[i], pts[i])[0] < 0.6:
		return
	var best := 1.6
	var high := 0.0
	below[i] = -1
	for s in net.inside(Rect2(pts[i], Vector2.ZERO).grow(12.0)):
		if net.kind[net.sway[s]] > 18 or net.has_flag(s, Streets.TUNNEL):
			continue
		var at := _beside(net, s, pts[i])
		var y := lerpf(Paving.top(net, s, net.sa[s]), Paving.top(net, s, net.sb[s]), at[1])
		var beside := net.reach(net.sway[s]) - net.width[net.sway[s]] / 20.0      # parking strip and pavement belong to it
		var far := at[0] - beside if at[0] > beside else minf(at[0], 0.0)
		if far < best and absf(y - ele[i]) < 1.5:        # not on a bridge above or below
			best = far
			below[i] = s
			high = y + (Paving.KERB if at[0] > beside * 0.5 and beside > 1.0 else 0.0)
	if below[i] >= 0:
		ele[i] = high
	elif city:
		ele[i] = city.height(pts[i]) + 0.2


## [metres from p to the edge of a street, 0 or less on it; place along it 0 ... 1].
static func _beside(net: Streets, s: int, p: Vector2) -> PackedFloat32Array:
	var a := net.flat(net.sa[s])
	var ab := net.flat(net.sb[s]) - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return PackedFloat32Array([p.distance_to(a + ab * t) - maxf(net.width[net.sway[s]] / 20.0, 0.75), t])


func _project(lat: float, lon: float) -> Vector2:
	var dlon := wrapf(lon - _lon0, -180.0, 180.0)
	return Vector2(deg_to_rad(dlon) * 6371000.0 * cos(deg_to_rad(_lat0)), -deg_to_rad(lat - _lat0) * 6371000.0)


func lat_lon(d: float) -> Vector2:
	var f := clampf(d / STEP, 0.0, pts.size() - 1.001)
	var p := pts[int(f)].lerp(pts[int(f) + 1], f - int(f))
	return Vector2(_lat0 - rad_to_deg(p.y / 6371000.0), _lon0 + rad_to_deg(p.x / (6371000.0 * cos(deg_to_rad(_lat0)))))


func _resample(p: PackedVector2Array, e: PackedFloat32Array) -> void:
	var op := PackedVector2Array([p[0]])
	var oe := PackedFloat32Array([e[0]])
	var next := STEP
	var done := 0.0
	for i in range(1, p.size()):
		var seg := p[i - 1].distance_to(p[i])
		while seg > 0.0 and next <= done + seg:
			var t := (next - done) / seg
			op.append(p[i - 1].lerp(p[i], t))
			oe.append(lerpf(e[i - 1], e[i], t))
			next += STEP
		done += seg
	pts = op
	ele = oe


## Moving average. With `pin` the window shrinks near the ends so they stay put
## (positions); without it the ends are smoothed as well (noisy heights).
func _smooth(a: PackedFloat32Array, r: int, pin := false) -> PackedFloat32Array:
	var n := a.size()
	var sum := PackedFloat64Array()
	sum.resize(n + 1)
	for i in n:
		sum[i + 1] = sum[i] + a[i]
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var w := mini(r, mini(i, n - 1 - i)) if pin else r
		var a0 := maxi(i - w, 0)
		var b0 := mini(i + w + 1, n)
		out[i] = (sum[b0] - sum[a0]) / (b0 - a0)
	return out


func _smooth_points(a: PackedVector2Array, r: int) -> PackedVector2Array:
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	for p in a:
		xs.append(p.x)
		ys.append(p.y)
	xs = _smooth(xs, r, true)
	ys = _smooth(ys, r, true)
	var out := PackedVector2Array()
	for i in a.size():
		out.append(Vector2(xs[i], ys[i]))
	return out


func _index() -> void:
	cells = {}
	for i in pts.size():
		var c := Vector2i((pts[i] / CELL).floor())
		if not cells.has(c):
			cells[c] = PackedInt32Array()
		cells[c].append(i)


## Riding the same road twice must give the same height both times, or the two
## roads would cut through each other. Crossings (bridges) are left alone.
func _join_parallel_passes() -> bool:
	var joined := false
	for i in range(1, pts.size() - 1):
		var dir := (pts[i + 1] - pts[i - 1]).normalized()
		var best := 10.0
		var match_i := -1
		var c := Vector2i((pts[i] / CELL).floor())
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for j in cells.get(c + Vector2i(dx, dy), PackedInt32Array()):
					if j > i - 15 or j < 1:
						continue
					var dist := pts[i].distance_to(pts[j])
					if dist < best and absf(dir.dot((pts[j + 1] - pts[j - 1]).normalized())) > 0.8:
						best = dist
						match_i = j
		if match_i >= 0:
			ele[i] = ele[match_i]
			joined = true
	return joined


func _limit_grade() -> void:
	var rise := MAX_GRADE * STEP
	for i in range(1, ele.size()):
		ele[i] = clampf(ele[i], ele[i - 1] - rise, ele[i - 1] + rise)


func _measure() -> void:
	var n := pts.size()
	length = (n - 1) * STEP
	grade.resize(n)
	side.resize(n)
	var soft := _smooth(ele, 3) if in_city else ele      # what the legs feel does not change from one metre to the next
	ascent = 0.0
	min_ele = ele[0]
	max_ele = ele[0]
	for i in n:
		var a := maxi(i - 2, 0)
		var b := mini(i + 2, n - 1)
		grade[i] = (soft[b] - soft[a]) / ((b - a) * STEP)
		var t := (pts[b] - pts[a]).normalized()
		side[i] = Vector2(-t.y, t.x)
		min_ele = minf(min_ele, ele[i])
		max_ele = maxf(max_ele, ele[i])
		if i > 0:
			ascent += maxf(soft[i] - soft[i - 1], 0.0)


## Point on the road, `lane` metres right of the centre line.
func at(d: float, lane := 0.0) -> Vector3:
	var f := clampf(d / STEP, 0.0, pts.size() - 1.001)
	var i := int(f)
	var t := f - i
	# subtract the origin first: 32-bit floats are too coarse far from zero
	var a := pts[i] - origin
	var b := pts[i + 1] - origin
	var p := a.cubic_interpolate(b, pts[maxi(i - 1, 0)] - origin, pts[mini(i + 2, pts.size() - 1)] - origin, t) + side[i].lerp(side[i + 1], t) * lane
	return Vector3(p.x, cubic_interpolate(ele[i], ele[i + 1], ele[maxi(i - 1, 0)], ele[mini(i + 2, ele.size() - 1)], t), p.y)


## Half the width of the road, and where on it the bicycle keeps (metres right of the middle).
func half_at(d: float) -> float:
	return track.at(track.half, d) if track else 3.0


func line_at(d: float) -> float:
	return track.at(track.line, d) if track else 1.3


## Where signs and posts stand, metres right of the middle: on the pavement, beyond the parking strip.
func verge_at(d: float, left := false) -> float:
	if left and track:
		return track.at(track.half, d) + track.at(track.park_l, d) + (0.45 if track.at(track.walk_l, d) > 1.0 else 0.9)
	return track.at(track.half, d) + track.at(track.park_r, d) + (0.45 if track.at(track.walk_r, d) > 1.0 else 0.9) if track else 3.9


func grade_at(d: float) -> float:
	var f := clampf(d / STEP, 0.0, pts.size() - 1.001)
	return lerpf(grade[int(f)], grade[int(f) + 1], f - int(f))


const LEAN := 4.2             # m/s2 sideways in a bend, a lean of about 23 degrees
const SLOWEST := 3.6          # m/s: turning on the spot

## How fast one may ride at d so that the bends ahead are not too fast, for somebody who rides at `speed` now.
func bend_limit(d: float, speed: float) -> float:
	var best := INF
	var i := int(d / STEP)
	for k in range(maxi(i, 2), mini(i + 2 + int(speed * speed / (2.0 * RideEngine.BRAKE * STEP)), pts.size() - 2)):
		var turn := absf((pts[k] - pts[k - 2]).angle_to(pts[k + 2] - pts[k])) / (2.0 * STEP)
		if turn < 0.012:
			continue
		var there := maxf(sqrt(LEAN / turn), SLOWEST)
		best = minf(best, sqrt(there * there + 2.0 * RideEngine.BRAKE * maxf(k * STEP - d - STEP, 0.0)))
	return best


func ele_at(d: float) -> float:
	var f := clampf(d / STEP, 0.0, pts.size() - 1.001)
	return lerpf(ele[int(f)], ele[int(f) + 1], f - int(f))


## Mean gradient between two distances.
func mean_grade(a: float, b: float) -> float:
	b = minf(b, length)
	return 0.0 if b - a < 1.0 else (ele_at(b) - ele_at(a)) / (b - a)


static func grade_color(g: float) -> Color:
	if g < -0.03: return Color("3db8ff")
	if g < 0.03: return Color("35d07f")
	if g < 0.06: return Color("ffd02e")
	if g < 0.09: return Color("ff8a1f")
	return Color("ff3b4e")

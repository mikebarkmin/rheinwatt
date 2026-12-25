extends SceneTree
## Rides every street of the map by calculation and notes where the line of the bicycle is not smooth:
##   godot --headless --path . -s tools/ride_lines.gd -- OUT.jsonl PART PARTS
## jerk: the turning changes abruptly, bump: the gradient does, jump: the bicycle moves further than it rides, wall: it touches a house. tools/ride_lines.sh runs all parts.

const LONG := 3000.0

var net: Streets
var seen := PackedByteArray()
var out: FileAccess
var sums := {metres = 0.0, jerk = 0, bump = 0, jump = 0, wall = 0, rides = 0}
var walls := {}                    # piece of land -> the outlines of its houses


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	net = Streets.shared()
	out = FileAccess.open(a[0], FileAccess.WRITE)
	var part := a[1].to_int()
	var parts := a[2].to_int()
	seen.resize(net.sa.size())
	var t0 := Time.get_ticks_msec()
	for s in net.sa.size():
		if net.sride[s] == 0 or seen[s] or posmod(floori(net.nodes[net.sa[s] * 3 + 2] / 1500.0), parts) != part or net.flat(net.sa[s]).distance_to(net.flat(net.sb[s])) < 1.0:
			continue
		for n: int in [net.sa[s], net.sb[s]]:
			if net.first[n + 1] > net.first[n]:
				_ride(Roam.new(net, n, net.name_of(s)))
				sums.rides += 1
				break
		seen[s] = 1
	print("DONE part %d: %s in %d s" % [part, sums, (Time.get_ticks_msec() - t0) / 1000])
	quit()


## The street with the most of what nobody has ridden yet.
func _pick(r: Roam, d: float) -> void:
	var j := r.next_junction(d)
	if j.is_empty() or j.has("asked"):
		return
	j.asked = true
	var best: int = j.pick
	var most := -1.0
	for i in j.options.size():
		var nodes: Array = j.options[i].nodes
		var worth := 0.5 if i == j.pick else 0.0
		for k in range(1, nodes.size()):
			var e := r._edge(nodes[k - 1], nodes[k])
			if e >= 0 and not seen[e]:
				worth += net.flat(nodes[k - 1]).distance_to(net.flat(nodes[k]))
		if worth > most:
			most = worth
			best = i
	if best != j.pick:
		r.steer(d, best - j.pick)


func _ride(r: Roam) -> void:
	var glide := Glide.new()
	var rates := PackedFloat32Array()
	var before := NAN
	var last := Vector3.INF
	var d := 6.0
	var idle := 0.0
	var quiet := {jerk = -99.0, bump = -99.0, jump = -99.0, wall = -99.0}
	while d < LONG and idle < 250.0:
		if int(d) % 20 == 6:
			r.plan(d + 60.0)
			_pick(r, d)
		var k := mini(int(d / Route.STEP), r.track.seg.size() - 1)
		var s := r.track.seg[k]
		if s >= 0:
			idle = idle + 1.0 if seen[s] else 0.0
			if not seen[s]: sums.metres += 1.0
			seen[s] = 1
		var way := glide.step(r, d)
		var yaw := atan2(way.dir.x, way.dir.z)
		var aside: Vector3 = way.dir.cross(Vector3.UP).normalized() * 0.3
		if s >= 0 and not net.has_flag(s, Streets.TUNNEL) and not _in_house(r, r.at(d)) and (_in_house(r, way.pos + aside) or _in_house(r, way.pos - aside)):
			_note(quiet, "wall", 1.0, r, d, s)
		if not is_nan(before):
			rates.append(rad_to_deg(angle_difference(before, yaw)))
			var i := rates.size() - 1
			var turning := r.road_span(d)
			if minf(d - turning.x, turning.y - d) > 14.0:
				if i > 2 and absf(rates[i] - rates[i - 2]) / 2.0 > 6.0:
					_note(quiet, "jerk", absf(rates[i] - rates[i - 2]) / 2.0, r, d, s)
				if last.distance_to(way.pos) > 1.6:
					_note(quiet, "jump", last.distance_to(way.pos), r, d, s)
				var bump := absf(r.ele_at(d + 4.0) - 2.0 * r.ele_at(d) + r.ele_at(d - 4.0)) / 4.0
				if bump > 0.07:
					_note(quiet, "bump", bump, r, d, s)
		before = yaw
		last = way.pos
		d += 1.0


func _in_house(r: Roam, at: Vector3) -> bool:
	var p := Vector2(at.x, at.z) + r.origin
	var key := Vector2i((p / 64.0).floor())
	if not walls.has(key):
		if walls.size() > 3000: walls.clear()
		walls[key] = ChunkBuilder.outlines(Streets.terrain(), Rect2(Vector2(key) * 64.0, Vector2.ONE * 64.0))
	return Things.inside_house(p, walls[key]) >= 0


func _note(quiet: Dictionary, type: String, much: float, r: Roam, d: float, s: int) -> void:
	if d - quiet[type] < 12.0:
		return
	quiet[type] = d
	sums[type] += 1
	var p := r.at(d) + Vector3(r.origin.x, 0, r.origin.y)
	var from := r.at(maxf(d - 12.0, 0.0)) + Vector3(r.origin.x, 0, r.origin.y)
	var m := Landmarks.to_map(Vector2(p.x, p.z))
	var v := Landmarks.to_map(Vector2(from.x, from.z))
	var near := INF                    # to a junction
	for j: Dictionary in r.junctions:
		near = minf(near, absf(j.arc - d))
	out.store_line(JSON.stringify({type = type, much = snappedf(much, 0.001), lat = snappedf(m.x, 1e-6), lon = snappedf(m.y, 1e-6), junction = roundi(minf(near, 999.0)), kind = net.kinds[net.kind[net.sway[s]]] if s >= 0 else "",
		street = net.name_of(s), bridge = s >= 0 and net.has_flag(s, Streets.BRIDGE), view = "%.6f, %.6f, %.1f, %.0f, -10" % [v.x, v.y, from.y + 2.6, fposmod(rad_to_deg(atan2(p.x - from.x, from.z - p.z)), 360.0)]}))

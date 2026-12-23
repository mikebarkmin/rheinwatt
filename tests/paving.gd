extends SceneTree
## The streets beside the ridden one: nothing of the land may cover them, they lie below the road being ridden,
## and rails lie flush in the streets they cross.
##   godot --headless --path . -s tests/paving.gd
const PLACES := ["Luegallee", "51.239552, 6.838371", "51.226311, 6.777076", "51.290900, 6.860700", "51.265652, 6.752763", "Gerresheim", "51.2690, 6.8420"]

var bad := 0
var _made := {}


func _init() -> void:
	var net := Streets.shared()
	if net == null:
		print("ok    no city map installed")
		quit()
		return
	for place: String in PLACES:
		seed(3)
		var r := Roam.new(net, net.find(place))
		var b := ChunkBuilder.new(r, true)
		var mid := Vector2i((r.pts[0] / 96.0).floor())
		var covered := 0
		var count := 0
		var worst := -INF
		var where := Vector2.ZERO
		for x in range(-1, 2):
			for y in range(-1, 2):
				var key := mid + Vector2i(x, y)
				var made := b.build(key)
				if made.paving.road.is_empty():
					continue
				var v: PackedVector3Array = made.paving.road[Mesh.ARRAY_VERTEX]
				for i in range(0, v.size(), 3):
					if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).normalized().y > -0.9:     # kerbs
						continue
					for w: Vector3 in [Vector3(0.98, 0.01, 0.01), Vector3(0.01, 0.98, 0.01), Vector3(0.01, 0.01, 0.98), Vector3(0.34, 0.33, 0.33), Vector3(0.5, 0.49, 0.01)]:
						var p := v[i] * w.x + v[i + 1] * w.y + v[i + 2] * w.z
						if p.x < 0.0 or p.z < 0.0 or p.x >= 96.0 or p.z >= 96.0:
							continue
						count += 1
						var over := _ground(made.verts, p) - p.y
						if over > 0.0:
							covered += 1
						if over > worst:
							worst = over
							where = Landmarks.to_map(Vector2(key) * 96.0 + Vector2(p.x, p.z))
		_check(count > 0 and covered <= count / 500, "%s: %d of %d points of the streets lie under the ground (highest %+.2f m at %.6f, %.6f)" % [place, covered, count, worst, where.x, where.y])
		var high := -INF
		for k in range(4, mini(300, r.track.bridge.size())):                # the paving under and beside the ridden road
			if r.track.bridge[k]:
				continue
			var p := r.at(k * 4.0)
			var on: Array = _paving(net, Vector2i((Vector2(p.x, p.z) / 96.0).floor())).level(Vector2(p.x, p.z))
			if on[1] >= 0:
				high = maxf(high, on[0] - p.y)
		_check(high < -0.01, "%s: the paving stays %.2f m below the ridden road" % [place, -high])
	var o := (net.flat(net.find("51.265652, 6.752763")) / 96.0).floor()
	var paving := _paving(net, Vector2i(o))
	var flush := 0
	for s in net.inside(Rect2(o * 96.0, Vector2.ONE * 96.0)):
		if net.kind[net.sway[s]] > 19 and not net.has_flag(s, Streets.TUNNEL | Streets.BRIDGE):
			flush += int(paving.level((net.flat(net.sa[s]) + net.flat(net.sb[s])) / 2.0)[1] >= 0)
	_check(flush > 3, "%d pieces of track lie flush in the streets at Freiligrathplatz" % flush)
	quit(1 if bad else 0)


func _paving(net: Streets, key: Vector2i) -> Paving:
	if not _made.has(key):
		var p := Paving.new(net, Vector2(key) * 96.0, 96.0)
		p.build(Image.create_empty(192, 192, false, Image.FORMAT_RGBA8))
		_made[key] = p
	return _made[key]


func _ground(v: PackedVector3Array, p: Vector3) -> float:
	var q := Vector2(p.x, p.z) / ChunkBuilder.Q
	var i := mini(int(q.x), ChunkBuilder.N - 1)
	var j := mini(int(q.y), ChunkBuilder.N - 1)
	var o := j * (ChunkBuilder.N + 1) + i
	var a := v[o].y
	var b := v[o + 1].y
	var c := v[o + ChunkBuilder.N + 1].y
	var d := v[o + ChunkBuilder.N + 2].y
	var u := q.x - i
	var w := q.y - j
	return a + u * (b - a) + w * (d - b) if u > w else a + w * (c - a) + u * (d - c)


func _check(ok: bool, text: String) -> void:
	print("ok    " if ok else "FAIL  ", text)
	if not ok:
		bad += 1

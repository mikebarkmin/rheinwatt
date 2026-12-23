extends SceneTree
## Street furniture stands beside the streets, not on them: godot --headless --path . -s tests/things.gd

var bad := 0


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	bad += int(not good)


func _init() -> void:
	var things := Things.shared()
	var net := Streets.shared()
	if things == null or net == null:
		print("ok    no city installed")
		quit()
		return
	ok("many things (%d)" % things.count, things.count > 40000)
	ok("only known kinds", Array(things.kinds).max() < Furniture.KINDS.size())
	var on_road := 0
	var tested := 0
	for i in range(0, things.count, 13):
		var p := things.roadside(net, i)
		if not p.is_finite():
			continue
		tested += 1
		for s in net.inside(Rect2(p, Vector2.ZERO).grow(14)):
			var way := net.sway[s]
			if net.sride[s] == 1 and net.kind[way] <= 13 and not net.has_flag(s, Streets.TUNNEL) and Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s])).distance_to(p) < net.width[way] / 20.0 + Roam.CUT:
				on_road += 1
				break
	ok("none on a carriageway (%d of %d)" % [on_road, tested], on_road == 0 and tested > things.count / 15)
	for street in ["Böhlerstraße", "Düsseldorfer Straße"]:
		var route := Roam.new(net, net.find(street + ", Meerbusch"), street)
		route.plan(1300)
		var stops := {}
		var overlaps := 0
		for k in route.pts.size() - 1:
			var a := route.pts[k]
			var b := route.pts[k + 1]
			for i in things.inside(Rect2(a, Vector2.ZERO).grow(14)):
				if things.kinds[i] not in [3, 4, 5, 6]:
					continue
				var p := things.roadside(net, i)
				if not p.is_finite():
					continue
				stops[i] = true
				var extent := things._footprints[things.kinds[i]]
				for corner: Vector2 in [Vector2.ONE, -Vector2.ONE, Vector2(1, -1), Vector2(-1, 1)]:
					var q := p + (extent * corner).rotated(-things.spots[i * 3 + 2])
					var c := Geometry2D.get_closest_point_to_segment(q, a, b)
					if q.distance_to(c) < route.half_at(k * Route.STEP + a.distance_to(c)):
						overlaps += 1
		ok("%s keeps %d stop objects clear of the ridden road (%d overlaps)" % [street, stops.size(), overlaps], stops.size() >= 4 and overlaps == 0)
	var town: City = Streets.terrain()
	if town:
		var within := 0
		var moved := 0
		var middle := Streets.project(51.3184, 6.5930)      # Fischeln, where the map puts lamps into houses
		for x in range(-4, 5):
			for y in range(-4, 5):
				var part := Rect2(middle + Vector2(x, y) * 96.0, Vector2.ONE * 96.0)
				var walls: Array = ChunkBuilder.outlines(town, part)
				for i in things.inside(part):
					var before := things.roadside(net, i)
					if before.is_finite() and Things.inside_house(before, walls) >= 0:
						moved += 1
					var p := things.roadside(net, i, Callable(), walls)
					if p.is_finite() and Things.inside_house(p, walls) >= 0:
						within += 1
		ok("none inside a house (%d would be, %d are)" % [moved, within], moved > 0 and within == 0)
	var base := (Streets.project(51.2352, 6.7520) / 96.0).floor() * 96.0
	var start := Time.get_ticks_usec()
	var tall := 0
	for x in 5:
		for y in 5:
			var done := things.build(net, base + Vector2(x - 2, y - 2) * 96.0, 96.0, func(_x: float, _z: float) -> float: return 30.0)
			for size: String in done:
				if not done[size].is_empty():
					var v: PackedVector3Array = done[size][Mesh.ARRAY_VERTEX]
					tall += int(size == "tall")
					if v.size() != done[size][Mesh.ARRAY_NORMAL].size() or v.size() != done[size][Mesh.ARRAY_COLOR].size():
						bad += 1
	ok("Oberkassel has lamps and stops everywhere (%d of 25 chunks)" % tall, tall >= 20)
	print("      %.1f ms for each chunk" % ((Time.get_ticks_usec() - start) / 25000.0))
	quit(mini(bad, 1))

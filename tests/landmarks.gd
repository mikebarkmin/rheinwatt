extends SceneTree
## Checks every landmark: it builds, is as tall and wide as its site says, faces outwards, and stays cheap. No internet.
var bad := 0


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: bad += 1


func _init() -> void:
	var total := [0, 0]
	var slow := 0.0
	for id: String in Landmarks.ids():
		var s := Landmarks.site(id)
		var t := Time.get_ticks_usec()
		var m := Landmarks.meshes(id)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		slow = maxf(slow, ms)
		var box: AABB = m[0].get_aabb()
		var tris := [0, 0]
		var clean := true
		for k in 2:
			if m[k] == null: continue
			for f in m[k].get_surface_count():
				var a: Array = m[k].surface_get_arrays(f)
				tris[k] += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
				for v: Vector3 in a[Mesh.ARRAY_VERTEX]: clean = clean and v.is_finite()
				for v: Vector3 in a[Mesh.ARRAY_NORMAL]: clean = clean and v.is_finite() and absf(v.length() - 1.0) < 0.02
			total[k] += tris[k]
		if m[1] == null and s.far: total[1] += tris[0]      # the others are only made close by
		var wide := maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
		var good: bool = clean and absf(box.end.y - s.tall) < 1.2 and wide < s.reach + 1.5 and wide > s.reach * 0.55 and box.position.y < 0.5
		ok("%s: %.1f m tall (%.1f), reaches %.0f m (%.0f), %d / %d triangles, %.0f ms" % [id, box.end.y, s.tall, wide, s.reach, tris[0], tris[1], ms], good)
		# the Zollhof is three buildings with a frame round every window, the bank of the Rhine is 1.4 km long, the canal of the Königsallee has 600 balusters
		ok("%s is light enough" % id, tris[0] < (25000 if id in ["zollhof", "rheinufer", "koe"] else 16000) and (m[1] == null or tris[1] < 4500))
		if m[1] != null: ok("%s from afar is as tall" % id, absf(m[1].get_aabb().end.y - box.end.y) < 1.0)
		var p := Landmarks.to_city(s.lat, s.lon)
		ok("%s is found where it stands" % id, id in Landmarks.near(Rect2(p - Vector2.ONE * 40, Vector2.ONE * 80)) and id not in Landmarks.near(Rect2(p + Vector2(3000, 3000), Vector2.ONE * 100)))
		if s.has("line"):
			var a := Landmarks.to_city(s.line[0][0], s.line[0][1])
			var b := Landmarks.to_city(s.line[1][0], s.line[1][1])
			ok("%s: axis %.0f m, deck %s" % [id, a.distance_to(b), s.deck], absf(a.distance_to(b) - s.profile[-1][0]) < 2.0 and s.piers.all(func(x): return x >= 0.0 and x <= s.profile[-1][0]))
			ok("%s keeps the lanes free" % id, _free(m[0], id))
	_alone()
	ok("positions survive the way to lat/lon and back", Landmarks.to_map(Landmarks.to_city(51.2, 6.8)).distance_to(Vector2(51.2, 6.8)) < 1e-4)
	var n := Landmarks.make("tonhalle")
	ok("a node with a near and a distant version", n.get_child_count() == 2)
	n.free()
	var tower := Landmarks.make("rheinturm")
	ok("the Rheinturm carries its clock", tower.has_node("clock"))
	tower.free()
	ok("the clock counts tens and units with 39 lamps", LightClock.digits(18, 47, 5) == PackedInt32Array([1, 8, 0, 4, 7, 0, 0, 5])
		and LightClock.GROUPS.reduce(func(sum: int, g: int) -> int: return sum + g, 0) == 39)
	ok("all together %d triangles near, %d from afar; slowest %.0f ms" % [total[0], total[1], slow], total[1] < 100000)
	print("OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


## No surveyed house may stick out of a modelled sight.
func _alone() -> void:
	var land : City = Streets.terrain()
	for id in ["zollhof", "haus_meer", "landtag", "marx_haus", "mannesmannhaus", "rathaus", "belsenplatz", "benediktus", "sakrament", "barbarossaplatz", "hafenpavillon", "burg_linn", "dicker_turm", "margareta", "triton", "osterath_mill", "lauvenburg"]:
		var s := Landmarks.site(id)
		var p := Landmarks.to_city(s.lat, s.lon)
		var left := []
		var reach: float = s.reach
		for h: Dictionary in land.houses(Rect2(p, Vector2.ZERO).grow(reach)):
			var mid := Vector2.ZERO
			for q: Vector2 in h.ring: mid += q / float(h.ring.size())
			if s.rings.any(func(r: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(mid, r)): continue
			var inside := 0.0 if Landmarks.PLAN.has(id) or mid.distance_to(p) > reach * 0.4 else 99.0
			for part: Array in Landmarks.PLAN.get(id, {a = []}).values() if id not in ["landtag", "zollhof"] else []:
				if part.size() < 6 or part[0] is Array: continue
				for piece: PackedVector2Array in Geometry2D.intersect_polygons(Transform2D(0, p) * Landmarks._points(part), h.ring): inside += absf(Landmarks._area(piece))
			if inside > 6.0: left.append("%d (%.0f m2)" % [h.id, inside])
		ok("%s stands alone %s" % [id, left], left.is_empty())


## Nothing may stand in the traffic lanes from the road up to 4.5 m above it.
func _free(m: ArrayMesh, id: String) -> bool:
	var f := Landmarks._frame(id)
	# metres from the axis that belong to moving traffic
	var lanes: Array = {theodor_heuss = [0.0, 7.4], oberkassel = [5.2, 14.0], rheinknie = [0.0, 13.5], flughafen = [2.6, 17.5], fleher = [3.6, 18.5], hammer = [5.6, 9.5], frings = [0.0, 15.0], uerdingen = [0.0, 5.4], drehbruecke = [0.0, 2.6], hafenbruecke = [0.0, 1.2]}[id]
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for t in range(0, v.size(), 3):
		for k in 12:                          # points spread over the triangle
			var w := Vector2(fposmod(k * 0.618, 1.0), (k + 0.5) / 12.0)
			if w.x + w.y > 1.0: w = Vector2.ONE - w
			var p := v[t] + (v[t + 1] - v[t]) * w.x + (v[t + 2] - v[t]) * w.y
			var q: Vector2 = Vector2(p.x, p.z) + f.mid - f.a
			var o: float = absf(q.dot(f.n))
			var above: float = p.y + Landmarks.RIVER - Landmarks._deck(f, q.dot(f.u))
			if above > 0.1 and above < 4.5 and o > lanes[0] and o < lanes[1]:
				print("      %.0f m along, %.1f m aside, %.1f m above" % [q.dot(f.u), o, above])
				return false
	return true

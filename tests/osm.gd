extends SceneTree
## Checks the mapped surroundings with a small made-up town. Needs no internet.
var bad := 0
var r := Route.new()


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: bad += 1


func _init() -> void:
	_run.call_deferred()


## A map element from corners in metres east and north of the start.
func way(id: int, tags: Dictionary, corners: Array) -> Dictionary:
	return {type = "way", id = id, tags = tags, geometry = corners.map(func(c): return ll(c[0], c[1]))}


func ll(x: float, y: float) -> Dictionary:
	return {lat = 51.0 + rad_to_deg(y / 6371000.0), lon = 7.0 + rad_to_deg(x / (6371000.0 * cos(deg_to_rad(51.0))))}


func box(x: float, y: float, w: float, h: float) -> Array:
	return [[x, y], [x + w, y], [x + w, y + h], [x, y + h], [x, y]]


func kind_at(land: OsmLand, x: float, y: float) -> int:
	var p := Vector2(x, -y)
	var key := Vector2i((p / OsmLand.SIZE).floor())
	var pics := OsmLand.paint(key, OsmLand.gather([land], key))
	var q := (p - Vector2(key) * OsmLand.SIZE) * 2.0
	return roundi(pics[1].get_pixel(int(q.x), int(q.y)).r * 255.0) & 7


## Water with a slanting shore across a chunk: the ground is cut exactly along it, a high bank becomes a quay, a low one runs out into it.
func _shores() -> void:
	var land := OsmLand.new(r, 0, r.pts.size() - 1, [])
	var ring: Array[PackedVector2Array] = [PackedVector2Array([Vector2(-50, 40), Vector2(150, 75), Vector2(150, 200), Vector2(-50, 200)])]
	for high: float in [4.0, 0.5]:
		land._at(Vector2i.ZERO).water = [[Shore.RIVER, 30.0, Rect2(-50, 40, 200, 160), ring, Rect2()]]
		var w := ChunkBuilder.N + 3
		var hs := PackedFloat32Array()
		hs.resize(w * w)
		hs.fill(30.0 + high)
		var most := PackedFloat32Array()
		most.resize(w * w)
		most.fill(99.0)
		var sea := Shore.flood([land], Vector2i.ZERO, hs, w, most)
		var g := {verts = PackedVector3Array(), norms = PackedVector3Array(), uvs = PackedVector2Array()}
		for j in ChunkBuilder.N + 1:
			for i in ChunkBuilder.N + 1:
				g.verts.append(Vector3(i, 0, j) * ChunkBuilder.Q + Vector3.UP * hs[(j + 1) * w + i + 1])
				g.norms.append(Vector3.UP)
				g.uvs.append(Vector2.ZERO)
		var sheet := Shore._cut(g, sea, Vector2.ZERO, Shore.Solid.new())
		var size := 0.0
		var low := INF
		for t in range(0, g.idx.size(), 3):
			size += absf(((g.verts[g.idx[t + 1]] as Vector3) - g.verts[g.idx[t]]).cross((g.verts[g.idx[t + 2]] as Vector3) - g.verts[g.idx[t]]).y) / 2.0
		for k: int in g.idx:
			low = minf(low, g.verts[k].y)
		ok("the shore is cut to the metre (%.0f m2 of land)" % size, absf(size - 96.0 * (48.75 + 65.55) / 2.0) < 12.0)
		ok("a bank %.1f m high %s" % [high, "ends in a wall" if high > 2.0 else "runs out into the water"], low > 33.9 if high > 2.0 else low > 30.0 and low < 30.3)
		ok("the water is level", sheet[Mesh.ARRAY_VERTEX].size() > 100 and Array(sheet[Mesh.ARRAY_VERTEX]).all(func(p: Vector3) -> bool: return is_equal_approx(p.y, 30.0)))


func _run() -> void:
	var track := []
	for i in 41:                    # 800 m due east
		var p := ll(i * 20.0, 0)
		track.append([p.lat, p.lon, 50.0])
	r.build(track)
	_shores()
	var golf := OsmLand.new(r, 0, r.pts.size() - 1, [
		way(90, {leisure = "golf_course"}, box(5, 10, 70, 50)),
		way(91, {golf = "bunker"}, box(25, 30, 12, 8))])
	ok("golf bunkers are sand inside grass", kind_at(golf, 30, 34) == OsmLand.Kind.SAND and kind_at(golf, 15, 20) == OsmLand.Kind.GRASS)
	var lots := OsmLand.new(r, 0, r.pts.size() - 1, [
		way(100, {amenity = "parking"}, box(80, 20, 32, 18)),
		way(101, {amenity = "parking", layer = "-1"}, box(20, 40, 20, 14))])
	ok("surface parking crosses a chunk seam", kind_at(lots, 90, 25) == OsmLand.Kind.HARD and kind_at(lots, 105, 25) == OsmLand.Kind.HARD)
	ok("underground parking leaves the surface alone", kind_at(lots, 25, 45) == OsmLand.Kind.OPEN)
	var row := []
	for i in 4:
		row.append(way(200 + i, {"building": "house", "building:levels": "3"}, box(86 + 5 * i, 20, 5, 10)))
	var plots := OsmLand.new(r, 0, r.pts.size() - 1, row)
	var builder := ChunkBuilder.new(r, true, [plots, plots] as Array[OsmLand])
	var slab := {ring = PackedVector2Array([Vector2(86, -20), Vector2(106, -20), Vector2(106, -30), Vector2(86, -30)]), code = 310011000, base = 50.0}
	var homes := builder._townhouses(slab, Vector2i(1, -1))
	ok("four distinct homes on one slab across chunks", homes.size() == 4 and homes.all(func(h): return h.levels == 3 and h.tall > 9.0))
	slab.ring[1].x = 122
	slab.ring[2].x = 122
	ok("a partial match preserves the survey", builder._townhouses(slab, Vector2i(1, -1)).is_empty())
	var lake := box(20, 100, 60, 60)
	var town := [
		way(1, {highway = "residential", name = "Teststraße", maxspeed = "50"}, [[-20, 0], [400, 0]]),
		way(2, {highway = "track", surface = "gravel", maxspeed = "100", oneway = "yes"}, [[400, 0], [820, 0]]),
		way(3, {highway = "secondary", name = "Querweg"}, [[200, -200], [200, 200]]),
		way(4, {"building": "house", "building:levels": "2"}, box(30, 12, 8, 14)),
		way(5, {building = "yes", height = "20 m"}, box(60, -40, 20, 20)),
		way(6, {building = "yes"}, box(100, -5, 12, 12)),
		way(7, {landuse = "forest"}, box(500, 20, 300, 150)),
		way(8, {barrier = "hedge"}, [[250, 10], [290, 10]]),
		way(9, {natural = "water"}, [[10, 30], [15, 30]]),
		way(10, {"building": "yes", "roof:colour": "nonsense", "building:levels": "?"}, [[300, 20], [310, 20], [310, 40], [300, 40], [300, 20]]),
		{type = "node", id = 11, lat = ll(50, 30).lat, lon = ll(50, 30).lon, tags = {natural = "tree"}},
		{type = "node", id = 12, lat = ll(50, 1).lat, lon = ll(50, 1).lon, tags = {natural = "tree"}},
		{type = "node", id = 13, lat = ll(70, 6).lat, lon = ll(70, 6).lon, tags = {highway = "street_lamp"}},
		{type = "relation", id = 14, tags = {type = "multipolygon", natural = "water"}, members = [
			{type = "way", role = "outer", geometry = lake.slice(0, 3).map(func(c): return ll(c[0], c[1]))},
			{type = "way", role = "outer", geometry = [ll(20, 100), ll(20, 160), ll(80, 160)]},
			{type = "way", role = "inner", geometry = box(40, 120, 20, 20).map(func(c): return ll(c[0], c[1]))}]},
		{type = "way", id = 15, tags = {building = "yes"}},
		way(16, {highway = "residential", name = "Linksweg"}, [[300, 0], [300, 150]]),
		way(17, {highway = "residential", name = "Nebenan"}, [[0, 60], [400, 60]]),
		{type = "node", id = 18, lat = ll(120, -7).lat, lon = ll(120, -7).lon, tags = {highway = "bus_stop", name = "Rathaus"}},
		{type = "spot", id = 1, tags = {i = "0"}},
		{type = "area", id = 1, tags = {admin_level = "8", name = "Musterstadt"}},
		{type = "area", id = 2, tags = {admin_level = "10", name = "Altdorf"}},
		{type = "spot", id = 2, tags = {i = "100"}},
		{type = "area", id = 1, tags = {admin_level = "8", name = "Musterstadt"}},
		{type = "area", id = 3, tags = {admin_level = "10", name = "Neudorf"}},
	]
	# what goes through the file must survive JSON
	var parsed: Variant = JSON.parse_string(JSON.stringify({elements = town}))
	var land := OsmLand.new(r, 0, r.pts.size() - 1, parsed.elements)
	var houses := []
	var trees := 0
	for c in land.cells.values():
		houses.append_array(c.houses)
		trees += c.trees.size()
	ok("three houses stand, the one on the road is left out", houses.size() == 3 and not houses.any(func(h): return int(h.id) == 6))
	var by := {}
	for h in houses: by[int(h.id)] = h
	ok("heights come from storeys or metres", is_equal_approx(by[4].tall, 6.7) and is_equal_approx(by[5].tall, 20.0))
	ok("a tree on the road is left out", trees == 1)
	ok("forest, water with an island, street", kind_at(land, 600, 90) == OsmLand.Kind.WOOD and kind_at(land, 30, 110) == OsmLand.Kind.WATER and kind_at(land, 50, 130) != OsmLand.Kind.WATER and kind_at(land, 200, 60) == OsmLand.Kind.HARD)
	ok("street name, crossing road ignored", land.names[20] == "Teststraße" and land.names[50] == "Teststraße" and land.names[150] == "")
	ok("asphalt, then gravel", land.surface[20] == 0 and land.surface[150] == 1)
	ok("one-way only where the map says so", land.single[20] == 0 and land.single[150] == 1)
	ok("posts only on the fast road", land.posts[20] == 0 and land.posts[150] == 1)
	var found := {}
	for c in land.crossings: found[c[1]] = c
	ok("side streets with their directions", found.size() == 2 and found.has("Querweg") and found.has("Linksweg")
		and found.Querweg[2] and found.Querweg[3] and found.Linksweg[2] and not found.Linksweg[3] and absi(found.Linksweg[0] - 75) < 2)
	ok("districts along the way", land.places[99] == ["Altdorf", "Musterstadt"] and land.places[100] == ["Neudorf", "Musterstadt"])
	var a := ChunkBuilder.new(r, true, [land] as Array[OsmLand])
	var b := ChunkBuilder.new(r, true, [land, land] as Array[OsmLand])
	var one := a.build(Vector2i(0, -1))
	ok("overlapping stretches show things once", one.buildings[Mesh.ARRAY_VERTEX].size() == b.build(Vector2i(0, -1)).buildings[Mesh.ARRAY_VERTEX].size())
	var flat := true
	for n: Vector3 in one.buildings[Mesh.ARRAY_NORMAL]:
		flat = flat and absf(n.length() - 1.0) < 0.01 and n.y > -0.01
	ok("walls and roofs have sound normals", flat)
	var out := true
	for h in [by[4], by[5]]:         # walls look away from the middle of the house
		var m := OsmLand.build_houses(Vector2i.ZERO, {houses = [h], walls = []}, func(_x, _z): return 0.0)
		var mid := Vector3.ZERO
		for p in h.ring: mid += Vector3(p.x, 0, p.y) / h.ring.size()
		for i in m[Mesh.ARRAY_VERTEX].size():
			var n: Vector3 = m[Mesh.ARRAY_NORMAL][i]
			if absf(n.y) < 0.01:
				out = out and n.dot(m[Mesh.ARRAY_VERTEX][i] - mid) > 0.0
	ok("walls face outwards", out)
	var q := OsmSource.query(r, 0, r.pts.size() - 1)
	ok("the question to the server starts at the route", q.contains("51.00000,7.00000") and q.count("(") == q.count(")"))
	await _stored_map(town)
	print("SOMETHING FAILED" if bad else "all good")
	quit(1 if bad else 0)


## The whole way through the world: stored file -> land -> chunks; then a broken file.
func _stored_map(town: Array) -> void:
	var file := "%s/%s.json.gz" % [OsmSource.CACHE, OsmSource.query(r, 0, r.pts.size() - 1).md5_text()]
	DirAccess.make_dir_recursive_absolute(OsmSource.CACHE)
	var f := FileAccess.open_compressed(file, FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	f.store_string(JSON.stringify({elements = town}))
	f.close()
	var w := World.new()
	root.add_child(w)
	w.load_route(r)
	w.finish_loading(0.0)
	ok("imaginary land asks nobody for a map", w.source.route == null and not w.credit.visible)
	w.set_real(true)
	for i in 300:
		w.update(0.0, Vector3.ZERO)
		await process_frame
		if not w.lands.is_empty(): break
	w.finish_loading(0.0)
	ok("the stored map is used without internet", w.lands.size() == 1 and w.stale.is_empty() and w.credit.visible and w.credit.text.contains("OpenStreetMap"))
	ok("chunks were built again with it", w.chunks[Vector2i(0, -1)].get_children().any(func(n): return n is MeshInstance3D and n.material_override == w.facade_mat))
	ok("the rider can see where they are", w.place_at(20.0) == ["Altdorf", "Musterstadt", "Teststraße"])
	var said := []
	for l in w.find_children("*", "Label3D", true, false): said.append(l.text)
	ok("signs: street, side streets, places, stop", ["Teststraße", "← Querweg →", "← Linksweg", "Altdorf", "Musterstadt", "Neudorf", "H", "Rathaus"].all(func(t): return t in said))
	w.set_real(false)
	w.finish_loading(0.0)
	ok("back to imaginary land", w.lands.is_empty() and not w.credit.visible)
	ok("a broken file is noticed", OsmSource.load_land(r, 0, 10, "user://nothing.gz") == null)
	w.queue_free()
	await process_frame

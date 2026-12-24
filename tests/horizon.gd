extends SceneTree
## The city in the distance: far houses look like the near ones they become, squares are cheap, trees are where the map has them.
var bad := 0


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: bad += 1


func _init() -> void:
	var city: Variant = Streets.terrain()
	if city == null:
		print("no city pack, nothing to check")
		quit()
		return
	var far := Horizon.new(city)
	for spot: Vector2 in [Vector2(1300, 1500), Vector2(300, 1200)]:        # Altstadt, Oberkassel
		_same_look(city, spot)
	var count := [0, 0]
	var tris := [0, 0]
	var trees := [0, 0]
	var most := 0
	var slow := 0.0
	var clean := true
	var here := Vector2(850, 1100)         # the meadow in Oberkassel, the old town in sight
	for x in range(-4, 8):
		for y in range(-4, 8):
			var d := here.distance_to((Vector2(x, y) + Vector2(0.5, 0.5)) * Horizon.TILE)
			if d > Horizon.REACH: continue
			var k := 0 if d < Horizon.CLEAR else 1
			var out := [null, null]
			var t := Time.get_ticks_usec()
			far._make_square(Vector2i(x, y), k == 0, out)
			slow = maxf(slow, (Time.get_ticks_usec() - t) / 1000.0)
			count[k] += 1
			trees[k] += out[1].size() / 16
			if out[0].is_empty(): continue
			tris[k] += out[0][Mesh.ARRAY_INDEX].size() / 3
			most = maxi(most, out[0][Mesh.ARRAY_VERTEX].size())
			for v: Vector3 in out[0][Mesh.ARRAY_VERTEX]: clean = clean and v.is_finite()
			for v: Vector3 in out[0][Mesh.ARRAY_NORMAL]: clean = clean and absf(v.length() - 1.0) < 0.02
	ok("%d squares with roofs, %d plain: %s house triangles, %s trees" % [count[0], count[1], tris, trees], tris[0] + tris[1] < 450000 and trees[0] + trees[1] < 9000 and trees[0] > 500)
	ok("the fullest square has %d corners, the slowest took %.0f ms on a worker" % [most, slow], most < 40000)
	ok("no broken corners", clean)
	far.free()
	var rim := OsmLand.limit()
	var inside := {areas = []}
	var past := {areas = []}
	OsmLand.beyond(Vector2i((rim.get_center() / OsmLand.SIZE).floor()), inside)
	OsmLand.beyond(Vector2i(((rim.end + Vector2(300, -3000)) / OsmLand.SIZE).floor()), past)
	ok("the land goes on past the edge of the map (%d plots) and none lies on it" % past.areas.size(), inside.areas.is_empty() and past.areas.size() > 0)
	print("OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


func _same_look(city: Variant, spot: Vector2) -> void:
	var height := func(x: float, z: float) -> float: return city.height(Vector2(x, z))
	var all := []
	var grid := {}
	for h: Dictionary in city.houses(Rect2(spot, Vector2.ZERO).grow(200.0)):
		var o := Houses._take(h, Transform3D(), height)
		if o == null: continue
		Houses._measured(o, Transform3D(), height)
		all.append(o)
		for x in range(floori(o.box.position.x / 16.0), floori(o.box.end.x / 16.0) + 1):
			for y in range(floori(o.box.position.y / 16.0), floori(o.box.end.y / 16.0) + 1):
				grid.get_or_add(Vector2i(x, y), []).append(o)
	var near: GDScript = Houses
	var takes_facts := near.has_method("facts")
	var same := [0, 0, 0]
	var n := 0
	for o in all:
		if o.given.tall < 4.5: continue
		Houses._look_around(o, grid)
		if takes_facts: near.call("_dress", o, Horizon._facts())
		else: near.call("_dress", o)
		var far := Horizon.dress(o.given, Horizon.Mason.measure(o.given))
		n += 1
		same[0] += int(far.look == o.look)
		same[1] += int(far.paint.is_equal_approx(o.paint))
		same[2] += int(far.tiles.is_equal_approx(o.tiles))
	ok("%d houses at %s: %d have the same look from afar, %d the same paint, %d the same roof" % [n, spot, same[0], same[1], same[2]], same[1] > n * 0.7 and same[2] > n * 0.7)

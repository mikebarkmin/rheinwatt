extends SceneTree
## Checks the building meshes: sound numbers, everything looks outwards, both kinds of input, signs.
const Shot := preload("res://tools/houses_shot.gd")
var bad := 0


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: bad += 1


func ground(x: float, z: float) -> float:
	return 2.0 + x * 0.01 - z * 0.005


func box(x: float, z: float, w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, z), Vector2(x + w, z), Vector2(x + w, z + d), Vector2(x, z + d)])


func build(houses: Array, pois := [], walls := [], streets := []) -> Dictionary:
	return Houses.build(houses, walls, pois, Transform3D(), ground, streets)


## Numbers finite, normals of length one, front sides where the normals point.
func sound(a: Array) -> bool:
	if a.is_empty():
		return false
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for k in v.size():
		if not v[k].is_finite() or not n[k].is_finite() or absf(n[k].length() - 1.0) > 0.01: return false
		if not a[Mesh.ARRAY_TEX_UV][k].is_finite() or not a[Mesh.ARRAY_TEX_UV2][k].is_finite(): return false
	for k in range(0, i.size(), 3):
		var c := (v[i[k + 1]] - v[i[k]]).cross(v[i[k + 2]] - v[i[k]])
		if c.length() > 0.001 and c.normalized().dot(n[i[k]]) > -0.5:
			print(a[Mesh.ARRAY_COLOR][i[k]].a * 255.0, v[i[k]], v[i[k + 1]], v[i[k + 2]], n[i[k]])
			return false      # Godot's front faces are clockwise
	return true


## Every wall and roof looks away from the middle of a box-shaped house.
func outward(a: Array, mid: Vector3) -> bool:
	for k in a[Mesh.ARRAY_VERTEX].size():
		var look := roundi(a[Mesh.ARRAY_COLOR][k].a * 255.0) % 32
		if look != Houses.Look.PLAIN and look != Houses.Look.AWNING and look != Houses.Look.RAIL and a[Mesh.ARRAY_NORMAL][k].dot(a[Mesh.ARRAY_VERTEX][k] - mid) < 0.0: return false
	return true


func _slope() -> void:
	var home := Shot.measured(17, Houses.Use.HOME, 10, 10, 14, 12, 9.0, false)
	var slope := func(_x: float, z: float) -> float: return 40.0 - (z - 10.0) / 6.0
	var street := [[Vector2(0, 5), Vector2(40, 5)]]
	var mesh: Array = Houses.build([home], [], [], Transform3D(), slope, street).arrays
	var floor_y := -INF
	var roof_y := -INF
	for i in mesh[Mesh.ARRAY_VERTEX].size():
		var v: Vector3 = mesh[Mesh.ARRAY_VERTEX][i]
		roof_y = maxf(roof_y, v.y)
		if is_equal_approx(v.z, 10.0) and v.y < 38.0:
			floor_y = maxf(floor_y, v.y - mesh[Mesh.ARRAY_TEX_UV][i].y)
	ok("uphill front floor meets the street without moving the roof", is_equal_approx(floor_y, 40.0) and is_equal_approx(roof_y, 48.0))
	ok("sloping lot keeps a sound mesh", sound(mesh))


func _init() -> void:
	_slope()
	_free_walls()
	_stepped()
	_sizes()
	for label: String in ["tank", "hall"]:
		var works := Shot.measured(21, Houses.Use.OFFICE, 10, 10, 20, 12, 16.0, false)
		works.industry = label
		var steel: Array = build([works]).arrays
		var distant := Horizon.dress(works, [])
		var expected := Houses.Look.TANK if label == "tank" else Houses.Look.HALL
		var matching := true
		for i in steel[Mesh.ARRAY_VERTEX].size():
			if absf(steel[Mesh.ARRAY_NORMAL][i].y) < 0.1:
				matching = matching and roundi(steel[Mesh.ARRAY_COLOR][i].a * 255.0) % 32 == expected
		ok(label + " uses industrial walls near and far", matching and sound(steel) and distant.look == expected and distant.panes == Horizon.Panes.NONE)
	var glass := Shot.measured(21, Houses.Use.WORKS, 10, 10, 20, 12, 4.0, true)
	glass.code = Houses.GREENHOUSE
	var panes: Array = build([glass]).arrays
	var styles := {}
	for c: Color in panes[Mesh.ARRAY_COLOR]:
		styles[roundi(c.a * 255.0)] = true
	ok("greenhouses have glass roofs and walls", sound(panes) and styles.has(Houses.Look.GLASS_ROOF) and styles.has(Houses.Look.GLASS_WALL))
	var good := [true, true, true, true]
	for use in Houses.Use.values():
		for k in 24:
			var pitched := k % 2 == 0
			var tall := 4.0 + k * 1.3
			var a := build([{id = 77 + k * 13, use = use, ring = box(10, 10, 14, 11), tall = tall, levels = float(1 + k / 3), shape = ["", "flat", "gabled", "hipped", "mansard", "pyramidal"][k % 6]}], [], [], [[Vector2(0, 0), Vector2(60, 0)]])
			var b := build([Shot.measured(77 + k * 13, use, 10, 10, 14, 11, tall, pitched)], [], [], [[Vector2(0, 0), Vector2(60, 0)]])
			good[0] = good[0] and sound(a.arrays) and outward(a.arrays, Vector3(17, 3, 15.5))
			good[1] = good[1] and sound(b.arrays) and outward(b.arrays, Vector3(17, 3, 15.5))
			var top := -INF
			for i in b.arrays[Mesh.ARRAY_VERTEX].size():
				if roundi(b.arrays[Mesh.ARRAY_COLOR][i].a * 255.0) % 32 != Houses.Look.PLAIN: top = maxf(top, b.arrays[Mesh.ARRAY_VERTEX][i].y)
			good[2] = good[2] and absf(top - ground(17, 15.5) - tall) < 0.05
			good[3] = good[3] and a.arrays[Mesh.ARRAY_INDEX].size() < 3 * 400
	ok("every use from the map: sound and outward", good[0])
	ok("every use as surveyed: sound and outward", good[1])
	ok("a surveyed house stands on the ground of the chunk with its height", good[2])
	ok("no house is expensive", good[3])
	var same := {id = 5, use = 1, ring = box(0, 0, 12, 12), tall = 15.0, levels = 4.0, shape = "flat"}
	ok("a house looks the same every time", str(build([same]).arrays) == str(build([same]).arrays))
	var red: Array = build([same.merged({wall = Color(0.8, 0.1, 0.1)})]).arrays
	ok("a given colour wins", absf(red[Mesh.ARRAY_COLOR][0].r - 0.8) < 0.01 and red[Mesh.ARRAY_COLOR][0].g < 0.2)
	# corners in every order, an L, slivers, doubled corners
	var rough := [PackedVector2Array([Vector2(0, 0), Vector2(0, 20), Vector2(8, 20), Vector2(8, 8), Vector2(20, 8), Vector2(20, 0)]), PackedVector2Array([Vector2(0, 0), Vector2(9, 0), Vector2(9, 0), Vector2(9, 9)]),
		PackedVector2Array([Vector2(0, 0), Vector2(30, 0.1), Vector2(30, 0.4), Vector2(0, 0.3)]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0)]), PackedVector2Array([Vector2(0, 0), Vector2(5, 5), Vector2(5, 0), Vector2(0, 5)])]
	var fine := true
	for r in rough:
		for shape in ["", "gabled", "hipped", "flat"]:
			var m := build([{id = 9, use = 0, ring = r, tall = 8.0, levels = 2.0, shape = shape}])
			fine = fine and (m.arrays.is_empty() or sound(m.arrays))
	ok("odd outlines do no harm", fine)
	ok("nothing gives nothing", build([]).arrays.is_empty() and build([]).signs.is_empty())
	ok("garden walls", sound(build([], [], [[1, Vector2(0, 0), Vector2(5, 3), 1.5, 0.2, Color.GREEN]]).arrays))
	# a row of three: no windows between neighbours
	var row := []
	for k in 3: row.append(Shot.measured(100 + k, 1, k * 10.0, 0, 10, 12, 16, false))
	var blocks := row.map(func(h: Dictionary) -> Dictionary: return h.merged({use = Houses.Use.WORKS}, true))
	var alone: int = build([blocks[1]]).arrays[Mesh.ARRAY_INDEX].size()
	var all: int = build(blocks).arrays[Mesh.ARRAY_INDEX].size()
	ok("walls between neighbours are left out", all < alone * 3 + 200)
	# a round tower is one front
	var ring := PackedVector2Array()
	for k in 32: ring.append(Vector2.from_angle(TAU * k / 32) * 12.0)
	var tower: Array = build([{id = 3, use = 2, ring = ring, tall = 40.0, levels = 11.0, shape = "flat"}]).arrays
	var wide := 0
	for k in tower[Mesh.ARRAY_VERTEX].size():
		if roundi(tower[Mesh.ARRAY_COLOR][k].a * 255.0) % 32 >= 10: wide = maxi(wide, int(tower[Mesh.ARRAY_TEX_UV2][k].x) & 16383)
	ok("a round tower has one continuous front", absf(wide / 50.0 - 24.0 * PI) < 1.0)
	# signs
	var street := [[Vector2(-20, -8), Vector2(80, -8)]]
	var pois := [[Vector2(5, 2), "Apotheke", "pharmacy"], [Vector2(5.5, 2), "Zum Anker", "pub"], [Vector2(15, 3), "Bäckerei Schmitz mit einem viel zu langen Namen", "bakery"], [Vector2(25, 11), "Hotel", "hotel"], [Vector2(70, 70), "Weit weg", "cafe"], [Vector2(5, 3), "", "cafe"]]
	var made := build(row, pois, [], street)
	var outside := true
	var apart := true
	for s in made.signs:
		var p := Vector2(s[1].x, s[1].z)
		for h in row: outside = outside and not Geometry2D.is_point_in_polygon(p, h.ring)
		outside = outside and absf(p.y + 0.2) < 0.01 and absf(absf(s[2]) - PI) < 0.01      # on the street side, facing it
		outside = outside and s[1].y > ground(p.x, p.y) + 2.0 and s[1].y < ground(p.x, p.y) + 5.0
		for o in made.signs:
			if o != s: apart = apart and s[1].distance_to(o[1]) > (s[0].length() * s[4] + o[0].length() * o[4]) * 0.3
	if not outside: print(made.signs)
	ok("signs hang outside on the street side", outside and made.signs.size() >= 3)
	ok("signs keep apart", apart)
	ok("the far and the nameless get none", not made.signs.any(func(s): return s[0] in ["Weit weg", ""]))
	ok("a pharmacy can be told apart", made.signs.any(func(s): return s[0] == "Apotheke" and s[3] == Houses.Sign.PHARMACY))
	var church := {id = 8, use = Houses.Use.CHURCH, ring = box(0, 0, 14, 30), tall = 16.0, shape = "gabled"}
	var high := 0.0
	for p in build([church]).arrays[Mesh.ARRAY_VERTEX]: high = maxf(high, p.y)
	ok("a church gets no tower the survey does not have", high < 19.0 and sound(build([church]).arrays))
	_looks()
	_real()
	print("SOMETHING FAILED" if bad else "all good")
	quit(1 if bad else 0)


func _style(h: Dictionary) -> int:
	var a: Array = build([h]).arrays
	for k in a[Mesh.ARRAY_VERTEX].size():
		var look := roundi(a[Mesh.ARRAY_COLOR][k].a * 255.0) % 32
		if absf(a[Mesh.ARRAY_NORMAL][k].y) < 0.1 and look >= 8: return look
	return -1


## Sheds, huts, halls and canopies are not taken for garages and offices.
func _looks() -> void:
	var hut := Shot.measured(31, Houses.Use.GARAGE, 0, 0, 5, 4, 2.8, false)
	ok("a garage is a garage", _style(hut) == Houses.Look.GARAGE)
	hut.code = Houses.HUTS[0]
	ok("a summer house is a hut", _style(hut) == Houses.Look.HUT)
	ok("a tall thin box has no roller door", _style(Shot.measured(32, Houses.Use.GARAGE, 0, 0, 5, 4, 8.0, false)) == Houses.Look.BOX)
	ok("a high works stays works", _style(Shot.measured(33, Houses.Use.WORKS, 0, 0, 50, 40, 16.0, false)) == Houses.Look.HALL)
	var town := Shot.measured(35, Houses.Use.GARAGE, 0, 0, 30, 1.2, 6.0, false)
	town.code = Houses.TOWN_WALLS[1]
	ok("a town wall is a plain wall", _style(town) == Houses.Look.BOX)
	var pit := Shot.measured(34, Houses.Use.GARAGE, 0, 0, 5, 4, 9.0, false)
	pit.code = 510069999
	ok("what nobody measured is left out", build([pit]).arrays.is_empty())
	var ids := Houses._look_ids
	var rising := true
	for i in range(1, ids.size()): rising = rising and ids[i] > ids[i - 1]
	var fits := true
	for i in range(0, ids.size(), 97):
		var l := Houses.looks(ids[i])
		fits = fits and l[0] < 32 and Houses.looks(l[2])[2] == l[2]
	ok("%d houses have a look of their own, their hosts follow nobody" % ids.size(), rising and fits)
	ok("an unknown house takes after itself", Houses.looks(5) == [0, 0, 5])


func _top(mesh: Array) -> float:
	var y := -INF
	for v: Vector3 in mesh[Mesh.ARRAY_VERTEX]: y = maxf(y, v.y)
	return y


## Free-standing walls on a hillside: surveyed ones keep their top, the others follow the ground, a pointed lid is no wall.
func _free_walls() -> void:
	var hill := func(x: float, _z: float) -> float: return 38.0 + x * 0.1
	var wall := Shot.measured(21, Houses.Use.GARAGE, 0, 10, 40, 0.4, 5.0, false)
	wall.code = Houses.FREE_WALLS[0]
	ok("a surveyed wall keeps its top", absf(_top(Houses.build([wall], [], [], Transform3D(), hill).arrays) - 43.0) < 0.3)
	wall = Shot.measured(21, Houses.Use.GARAGE, 0, 10, 40, 0.4, 3.0, false)
	wall.code = Houses.FREE_WALLS[0]
	var low := true
	for v: Vector3 in Houses.build([wall], [], [], Transform3D(), hill).arrays[Mesh.ARRAY_VERTEX]: low = low and v.y < hill.call(v.x, v.z) + 1.4
	ok("an unmeasured wall is a parapet along the ground", low)
	wall = Shot.measured(21, Houses.Use.GARAGE, 0, 10, 10, 10, 8.0, false)
	wall.code = Houses.FREE_WALLS[0]
	wall.roof = PackedVector3Array([Vector3(0, 38, 10), Vector3(10, 38, 10), Vector3(5, 46, 15)])
	ok("a pointed lid on the ground is no wall", Houses.build([wall], [], [], Transform3D(), hill).arrays.is_empty())


## A wall with a lower annex at its end is no gable: it has windows up to the top.
func _stepped() -> void:
	var home := Shot.measured(17, Houses.Use.HOME, 10, 10, 14, 12, 18.0, false)
	home.walls[0] = PackedVector3Array([Vector3(24, 38, 10), Vector3(10, 38, 10), Vector3(10, 56, 10), Vector3(18, 56, 10), Vector3(18, 46, 10), Vector3(24, 46, 10)])
	var flat := func(_x: float, _z: float) -> float: return 38.0
	var h: Houses.House = Houses._take(home, Transform3D(), flat)
	Houses._measured(h, Transform3D(), flat)
	ok("a stepped wall is no gable", h.walls.all(func(w: Houses.Wall) -> bool: return not w.gable and absf(w.eave - w.top) < 0.1))


## Sizes far from the middle of the map, houses on the plot of a sight.
func _sizes() -> void:
	ok("sizes are right far out", absf(absf(ChunkBuilder.size_of(box(12529.3, -12416.7, 2.5, 2.0))) - 5.0) < 0.05)
	var plot := box(12000, 9000, 20, 20)
	var plots := [[Rect2(12000, 9000, 20, 20), plot]]
	ok("a house on the plot of a sight is found, a neighbour is not",
		ChunkBuilder.in_a_sight({ring = box(12005, 9005, 10, 10)}, plots) and not ChunkBuilder.in_a_sight({ring = box(12018, 9005, 10, 10)}, plots))


## Houses at lanes give way by GIVE at the most.
func _way(city: City) -> void:
	var net := Streets.shared()
	var most := 0.0
	var gates := 0
	var given := 0
	for at: Vector2 in [Streets.project(51.181232, 6.805847), Vector2(-300, 850), Vector2(1500, 0)]:
		for h: Dictionary in city.houses(Rect2(at, Vector2.ZERO).grow(150.0)):
			var before: PackedVector2Array = h.ring.duplicate()
			if not ChunkBuilder.make_way(net, h):
				continue
			var far := 0.0
			for i in before.size(): far = maxf(far, before[i].distance_to(h.ring[i]))
			most = maxf(most, far)
			given += int(far > 0.0)
			gates += int(h.has("lanes"))
	ok("%d houses give way by %.2f m at most, %d have a gate" % [given, most, gates], given > 0 and gates > 0 and most < ChunkBuilder.GIVE + 0.01)


## The surveyed city, if it is there.
func _real() -> void:
	if not ResourceLoader.exists("res://scripts/city.gd") or not DirAccess.dir_exists_absolute("res://city/duesseldorf"):
		return
	var script: GDScript = load("res://scripts/city.gd")
	var city: Variant = script.open() if script.can_instantiate() else null
	if city == null:
		return
	_way(city)
	for h in city.houses(Rect2(-2260, -280, 100, 100)):
		if h.id == ChunkBuilder.HEERDT_BLOCK:
			var wings := ChunkBuilder._heerdt_wings(h)
			var mesh := Houses.build(wings, [], [], Transform3D(), func(x, z): return city.height(Vector2(x, z)))
			ok("the Heerdt wings have a lined passage", wings.size() == 3 and wings[2].has("lanes") and sound(mesh.arrays))
	var count := 0
	var good := true
	for x in 3:
		for y in 3:
			var at := Vector2(-300 + x * 96, 850 + y * 96)
			var list: Array = city.houses(Rect2(at, Vector2(96, 96)))
			count += list.size()
			var m := Houses.build(list, [], [], Transform3D(Basis(), Vector3(-at.x, 0, -at.y)), func(lx, lz): return city.height(at + Vector2(lx, lz)))
			good = good and (m.arrays.is_empty() or sound(m.arrays))
	ok("the real city: %d houses" % count, good and count > 0)

extends SceneTree
## Cars, trams, buses, ships and the lines they run on.  godot --headless --path . -s tests/vehicles.gd
var failed := 0

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void: _run.call_deferred()

func _run() -> void:
	var rail := ["tram_front", "tram_middle", "tram_back", "rail_front", "rail_middle", "rail_back"]
	var road: Array = Vehicles.CARS.keys() + ["bus"]
	var bad := []
	for what: String in road + rail + Array(Vehicles.FLEET) + Array(Vehicles.BOATS):
		for far: String in ["", "_far"]:
			var m := Vehicles.mesh(what + far)
			if m == null:
				bad.append(what + far + " is missing")
				continue
			var many: int = m.surface_get_array_index_len(0) / 3
			if many > (9000 if far.is_empty() else 2500): bad.append("%s%s has %d triangles" % [what, far, many])
			if what in road and absf(m.get_aabb().position.y) > 0.03: bad.append("%s%s stands at %.2f m" % [what, far, m.get_aabb().position.y])
			if what in Vehicles.CARS and (m.get_aabb().size.x > 2.6 or m.get_aabb().size.z > 7.0): bad.append(what + far + " is too large")
			if what in Vehicles.FLEET and m.get_aabb().end.y > 12.0: bad.append(what + far + " is too tall for the bridges")
	_check(bad.is_empty(), "every vehicle has a model for near and far %s" % [bad])
	for moving in 2:
		var sum := 0
		for what: String in Vehicles.CARS: sum += int(Vehicles.CARS[what][moving])
		_check(sum == 100, "the shares of %s cars add up: %d" % [["parked", "moving"][moving], sum])
	var taxis := 0
	for i in 10000:
		if Vehicles.pick(i)[0] == "taxi": taxis += 1
	_check(taxis == 100 and Vehicles.pick(4711) == Vehicles.pick(4711), "one parked car in a hundred is a taxi")

	var tram := Vehicles.node("rail_front")
	Vehicles.sign(tram, "U75", "Neuss Hbf")
	var words := tram.find_children("*", "Label3D", true, false)
	_check(words.size() == 3 and (words[0] as Label3D).text == "U75  Neuss Hbf", "a tram says where it goes, in front and on both sides")
	tram.free()

	var a := Streets.project(51.23292, 6.75210)
	var b := Streets.project(51.23150, 6.75780)
	var on := Vector2(b.x - a.x, b.y - a.y).normalized()
	var found := {}
	for i in 21:
		for l in TransitLines.at(Vector2(a.x, a.y).lerp(Vector2(b.x, b.y), i / 20.0), on, false, 40.0): found[TransitLines._all[l][0]] = true
	_check(found.has("U75") and found.has("U76") and found.has("U77") and not found.has("704"), "the lines on Luegallee: %s" % [found.keys()])
	_check(TransitLines.low_floor(["U71", "", TransitLines.RAIL]) and not TransitLines.low_floor(["U75", "", TransitLines.RAIL]), "low-floor trams on U71, high ones on U75")
	_check(TransitLines.along(PackedVector2Array([Vector2(1e6, 1e6), Vector2(1e6 + 20.0, 1e6)]), true, 0.5).is_empty(), "no line where nothing runs")
	print("ALL CHECKS PASSED" if failed == 0 else "%d FAILED" % failed)
	quit(1 if failed else 0)

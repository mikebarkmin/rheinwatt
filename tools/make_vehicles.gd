extends SceneTree
## Draws the cars, buses, trams and ships and writes them to models/vehicles/. Run it after a change in tools/vehicle_*.gd:
##   godot --headless --path . -s tools/make_vehicles.gd [-- NAME ...]

const Kit := preload("res://tools/vehicle_kit.gd")
const Cars := preload("res://tools/vehicle_cars.gd")
const Ships := preload("res://tools/vehicle_ships.gd")
const Rail := preload("res://tools/vehicle_rail.gd")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://models/vehicles")
	var only := OS.get_cmdline_user_args()
	var all := {}
	for what: String in Cars.CARS:
		all[what] = Cars.car.bind(what)
	all["taxi"] = func(k: Kit, fine: bool) -> void:
		Cars.car(k, "estate", fine)
		Cars.taxi_sign(k, Cars.CARS.estate, fine)
	all["camper"] = func(k: Kit, fine: bool) -> void:
		Cars.car(k, "bus_van", fine)
		Cars.camper(k, Cars.CARS.bus_van, fine)
	all["bus"] = func(k: Kit, fine: bool) -> void: Rail.bus(k, fine)
	for high: bool in [false, true]:
		for part: int in [1, 0, -1]:
			all["%s_%s" % ["rail" if high else "tram", ["middle", "front", "back"][part]]] = func(k: Kit, fine: bool) -> void: Rail.tram(k, high, part, fine)
	for load: String in ["container", "coal", "gravel", "hatch", "tanker"]: all["barge_" + load] = func(k: Kit, fine: bool) -> void: Ships.barge(k, load, fine)
	all.merge({"convoy": Ships.convoy, "excursion": Ships.excursion, "hotel": Ships.hotel, "ferry": Ships.ferry, "sailboat": Ships.sailboat, "motorboat": Ships.motorboat})
	for what: String in all:
		if not only.is_empty() and not what in only: continue
		var line := what
		for fine: bool in [true, false]:
			var k := Kit.new()
			var make: Callable = all[what]
			if Cars.CARS.has(what): Cars.car(k, what, fine)
			else: make.call(k, fine)
			var mesh := k.mesh()
			ResourceSaver.save(mesh, "res://models/vehicles/%s%s.res" % [what, "" if fine else "_far"], ResourceSaver.FLAG_COMPRESS)
			line += "   %d triangles" % (mesh.surface_get_array_index_len(0) / 3)
		print(line)
	quit()

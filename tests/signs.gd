extends SceneTree
# The rider can see the road signs: none stands in or behind a house or wall.

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "":
		print("FAIL set XDG_DATA_HOME to an empty folder first")
		quit(1)
		return
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var failed := false
	for from: String in ["Himmelgeister Landstraße", "Düsseldorfer Straße"]:
		main.load_roam(from)
		main.start_ride()
		main.set_physics_process(false)
		var w: World = main.world
		var hidden := 0
		var signs := 0
		var rings := 0
		for d: float in [30.0, 330.0, 630.0]:
			main.route.plan(d)
			main.engine.distance = d
			await process_frame
			w.finish_loading(d)
			for piece: int in w.roads:
				var road: Node3D = w.roads[piece]
				for l: Label3D in road.find_children("*", "Label3D", true, false):
					var q := Vector2(l.global_position.x, l.global_position.z) + main.route.origin as Vector2
					var first := clampi(int(piece * World.ROAD_CHUNK / Route.STEP), 0, main.route.pts.size() - 1)
					var near := first         # the rider looks at it from 12 m before, on the stretch to which it belongs: the ride may come by again
					for i in range(first, mini(first + ceili(World.ROAD_CHUNK / Route.STEP) + 1, main.route.pts.size())):
						if main.route.pts[i].distance_squared_to(q) < main.route.pts[near].distance_squared_to(q):
							near = i
					var look := PackedVector2Array([main.route.pts[maxi(near - 3, 0)], q])
					signs += 1
					for c: Node3D in w.chunks.values():
						if c == null or not c.has_meta("rings"):
							continue
						for ring: PackedVector2Array in c.get_meta("rings"):
							rings += 1
							if not Geometry2D.intersect_polyline_with_polygon(look, ring).is_empty():
								hidden += 1
		var good := signs > 0 and rings > 0 and hidden == 0
		failed = failed or not good
		print("%s signs from %s: %d seen, %d behind or in a house" % ["ok  " if good else "FAIL", from, signs, hidden])
	quit(int(failed))

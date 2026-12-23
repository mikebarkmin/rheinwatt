extends SceneTree
## A picture of the city from any spot, without rider or display:
##   godot --path . -s tools/view_shot.gd -- OUT.png "LAT,LON" HEIGHT "LAT,LON" HEIGHT [FOV] [more groups of five or six ...; separated by /]
## The first pair is the eye, the second what it looks at; heights in metres above the ground.
func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var set := []
	for a in OS.get_cmdline_user_args() + PackedStringArray(["/"]):
		if a != "/":
			set.append(a)
			continue
		var p := _place(set[1])
		var q := _place(set[3])
		main.load_roam(set[1])
		main.ui.visible = false
		main.set_process(false)
		main.set_physics_process(false)
		main.rider.visible = false
		var world: Node = main.world
		var city: Variant = Streets.terrain()
		var origin: Vector2 = main.route.origin
		var cam: Camera3D = main.cam
		cam.fov = set[5].to_float() if set.size() > 5 else 50.0
		cam.position = Vector3(p.x - origin.x, city.height(p) + set[2].to_float(), p.y - origin.y)
		cam.look_at(Vector3(q.x - origin.x, city.height(q) + set[4].to_float(), q.y - origin.y))
		for i in 420:
			world.update(0.0, cam.position)
			await process_frame
		root.get_texture().get_image().save_png(set[0])
		set.clear()
	main.queue_free()
	await process_frame
	quit()


func _place(t: String) -> Vector2:
	var f := t.split_floats(",")
	return Streets.project(f[0], f[1])

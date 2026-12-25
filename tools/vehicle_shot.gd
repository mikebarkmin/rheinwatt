extends SceneTree
## Pictures of single vehicles and boats without the city, needs a display:
##   godot --path . -s tools/vehicle_shot.gd -- OUT.png NAME[:PAINT[:dyed]] ... [turn=DEG] [up=DEG] [far] [zoom=1.0]
## Side by side in the order given; "far" shows the simple shapes. dyed: a boat with a coloured hull.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var turn := 35.0
	var up := 18.0
	var zoom := 1.0
	var far := false
	var x := 0.0
	var tall := 0.0
	var buf := PackedFloat32Array()
	var names := PackedStringArray(Vehicles.CARS.keys()) + Vehicles.FLEET + Vehicles.BOATS
	var stage := Node3D.new()
	root.add_child(stage)
	for a: String in args:
		if a.begins_with("turn="): turn = a.substr(5).to_float()
		elif a.begins_with("up="): up = a.substr(3).to_float()
		elif a.begins_with("zoom="): zoom = a.substr(5).to_float()
		elif a == "far": far = true
	for a: String in args:
		if "=" in a or a == "far": continue
		var bits := a.split(":")
		var box := Vehicles.mesh(bits[0]).get_aabb()
		var wide := maxf(box.size.x, minf(box.size.z, 12.0) * 0.75) + 0.8
		var paint := Color(bits[1]) if bits.size() > 1 else Color("2f5b9c")
		if names.has(bits[0]): Vehicles._put(buf, Vector3(x + wide / 2.0, 0, 0), deg_to_rad(turn), Vector3.ONE, paint, names.find(bits[0]))
		else:
			var n := Vehicles.node(bits[0], paint, 1e4)
			n.position.x = x + wide / 2.0
			n.rotation.y = deg_to_rad(turn)
			stage.add_child(n)
		if bits.size() > 2: buf[-1] += 0.5
		x += wide
		tall = maxf(tall, minf(box.end.y, 5.0))
	Vehicles.show(stage, buf, 0.001 if far else 1e4, 1e5)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, 30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80
	root.add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("bfe3f2")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = e
	root.add_child(we)
	var ground := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(400, 400)
	ground.mesh = p
	ground.material_override = Cyclist.cel(Color("8fb4cc"), 0, 0)
	root.add_child(ground)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30
	cam.make_current()
	var dist := maxf(tall * 0.75, x * 0.31) / tan(deg_to_rad(15.0)) / zoom
	var mid := Vector3(x / 2.0, tall * 0.42, 0)
	cam.position = mid + Vector3(0, sin(deg_to_rad(up)), cos(deg_to_rad(up))) * dist
	cam.look_at(mid)
	for i in 6: await process_frame
	root.get_texture().get_image().save_png(out)
	quit()

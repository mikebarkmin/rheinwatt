extends SceneTree
## Screenshots for checking the look. Parts are independent, so run them side by side:
##   godot --path . -s tools/shots.gd -- OUT_DIR PART[,PART] [ROUTE.gpx] [DISTANCE]
## BIKE=cross and RIDER=man in the environment pick the bike and the rider.
## Parts: menu, outfit, third, first, side, overview, pause, gate, finish, fps, close (the models from near), pedal (a turn of the cranks)
var main: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if args.size() > 2: main.load_route(args[2])
	main.sensors.sim_power = 210
	if OS.has_environment("BIKE"): main.set_bike(OS.get_environment("BIKE"))
	if OS.has_environment("RIDER"): main.set_figure(OS.get_environment("RIDER"))
	for part in args[1].split(","):
		await _part(part, args[0], float(args[3]) if args.size() > 3 else 1650.0)
	main.queue_free()   # let worker tasks end before the engine does
	await process_frame
	quit()


func _part(part: String, out: String, distance: float) -> void:
	if part == "menu":
		await _shot(out + "/menu.png")
		return
	if part == "outfit":      # the outfit menu, slot by slot, in something else than the team kit
		main.ui.outfit_button.pressed.emit()
		var k := 0
		for slot: String in RiderKit.SLOTS:
			k += 1
			main.ui.wardrobe.show_slot(slot)
			main.ui.wardrobe._pick_model(RiderKit.WEAR[slot].keys()[k % RiderKit.WEAR[slot].size()])
			if k > 1: main.ui.wardrobe._pick_colour(0, main.ui.wardrobe._palette(0)[(k * 3 - 1) % main.ui.wardrobe._palette(0).size()])
			for i in 90: await process_frame
			await _shot(out + "/outfit_" + slot + ".png")
		main.ui.wardrobe.close()
		return
	main.start_ride()
	if part in ["gate", "finish"]:
		distance = main.route.length - (30.0 if part == "gate" else 7.0)
	main.engine.distance = distance
	main.engine.speed = 4.0
	main.world.finish_loading(distance)
	if part in main.VIEWS: main.view = part
	main.snap_camera = true
	if part == "pause":
		for i in 8: await process_frame
		main.toggle_pause()
	if part == "fps":
		for v in main.VIEWS:
			main.view = v
			await create_timer(0.7).timeout
			var n := Engine.get_frames_drawn()
			var t := Time.get_ticks_usec()
			await create_timer(2.0).timeout
			print("%s: %.0f fps, %d triangles, %d draw calls" % [v, (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - t),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		return
	if part == "close":      # model check: hands, face, whole rider
		main.set_process(false)
		main.ui.visible = false
		for i in 4: await process_frame
		var b: Transform3D = main.rider.global_transform
		for v in [["hands", Vector3(0.05, 1.42, -0.28), Vector3(0.10, 0.9, -0.62), 40.0], ["face", Vector3(0.45, 1.70, -1.15), Vector3(0, 1.64, -0.33), 32.0], ["full", Vector3(2.3, 1.1, -1.5), Vector3(0, 0.88, -0.08), 42.0], ["back", Vector3(-1.5, 1.6, 1.9), Vector3(0, 0.95, -0.1), 42.0],
				["drive", Vector3(1.0, 0.55, 0.35), Vector3(0, 0.33, 0.16), 34.0], ["levers", Vector3(0.45, 1.15, -1.35), Vector3(0.02, 0.86, -0.58), 34.0]]:
			main.cam.position = b * v[1]
			main.cam.look_at(b * v[2])
			main.cam.fov = v[3]
			await _shot(out + "/" + v[0] + ".png")
		return
	if part == "pedal":
		main.set_process(false)
		main.ui.visible = false
		for i in 4: await process_frame
		var b: Transform3D = main.rider.global_transform
		main.cam.position = b * Vector3(1.9, 1.0, -0.9)
		main.cam.look_at(b * Vector3(0, 0.75, 0))
		main.cam.fov = 38.0
		for k in 4:
			main.rider.pose(k * PI / 2, 0.0)
			await _shot(out + "/pedal%d.png" % k)
		return
	if part == "finish":
		while main.state != main.State.FINISH: await process_frame
	await _shot(out + "/" + part + ".png")


func _shot(path: String) -> void:
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

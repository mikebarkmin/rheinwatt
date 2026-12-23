extends SceneTree
## Screenshots of mapped surroundings, from the stored map (load the route in the game first):
##   godot --path . -s tools/osm_shots.gd -- OUT_DIR ROUTE.gpx VIEW DISTANCE [DISTANCE ...]
func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.world.source.set_process(false)
	main.load_route(a[1])
	main.ui.real.button_pressed = true
	main.start_ride()
	main.view = a[2]
	for d in a.slice(3):
		main.engine.distance = float(d)
		main.engine.speed = 5.0
		main.set_physics_process(false)
		for i in 600:
			await process_frame
			if i > 20 and main.world.source.is_idle(): break
			if i > 20 and main.world.source.status.begins_with("Loading"): break
		main.world.finish_loading(float(d))
		main.snap_camera = true
		var n := Engine.get_frames_drawn()
		var t := Time.get_ticks_usec()
		await create_timer(1.0).timeout
		print("%s %s m: %.0f fps, %d triangles, %d stretches, %s" % [a[2], d, (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - t),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), main.world.lands.size(), main.world.source.status])
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], a[2], d])
	main.queue_free()
	await process_frame
	quit()

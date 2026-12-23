extends SceneTree
## Screenshots of free roam:  godot --path . -s tools/roam_shots.gd -- OUT_DIR "START" VIEW DISTANCE [DISTANCE ...]
func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.load_roam(a[1])
	main.start_ride()
	main.view = a[2]
	main.set_physics_process(false)
	for d in a.slice(3):
		for x in range(int(main.engine.distance), int(d), 100):
			main.route.plan(x)
		main.engine.distance = float(d)
		main.engine.speed = 5.0
		main.route.plan(float(d))
		await process_frame
		var t0 := Time.get_ticks_msec()
		main.world.finish_loading(float(d))
		t0 = Time.get_ticks_msec() - t0
		main.snap_camera = true
		await create_timer(0.4).timeout
		var n := Engine.get_frames_drawn()
		var t := Time.get_ticks_usec()
		await create_timer(1.0).timeout
		print("%s %s m: %.0f fps, %d triangles, %d draws, loaded in %d ms, %s" % [a[2], d, (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - t),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), t0, main.world.place_at(float(d))])
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [a[0], a[1].validate_filename().left(12).replace(" ", "_"), a[2], d])
	main.queue_free()
	await process_frame
	quit()

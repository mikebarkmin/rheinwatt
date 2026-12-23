extends SceneTree
## Rides through free roam for 35 s with random turns and reports how even the frames are:
##   godot --path . -s tools/ride_check.gd -- "START" [km/h]
func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.load_roam(a[0])
	main.start_ride()
	main.set_physics_process(false)
	var v := (a[1].to_float() if a.size() > 1 else 36.0) / 3.6
	var frames := PackedFloat32Array()
	var slow := []
	var last := Time.get_ticks_usec()
	var begin := last
	var asked := -1.0
	while last - begin < 35e6:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1e6
		last = now
		if now - begin > 2e6:
			frames.append(dt * 1000.0)
			if dt > 0.025: slow.append("%.0f ms at %.0f m" % [dt * 1000.0, main.engine.distance])
		main.engine.speed = v
		main.engine.distance += v * dt
		main.route.plan(main.engine.distance)
		main.route.changed = INF
		var j: Dictionary = main.route.next_junction(main.engine.distance)
		if not j.is_empty() and j.arc != asked and j.arc - main.engine.distance < 120.0:
			asked = j.arc
			main.steer([-1, 0, 1].pick_random())
	frames.sort()
	print("%s: %.0f m, %d frames, median %.1f ms, 99 %% under %.1f ms, 99.9 %% under %.1f ms, worst %.1f ms, over 25 ms: %d %s" % [a[0], main.engine.distance, frames.size(), frames[frames.size() / 2],
		frames[int(frames.size() * 0.99)], frames[int(frames.size() * 0.999)], frames[-1], slow.size(), slow.slice(0, 8)])
	main.queue_free()
	await process_frame
	quit()

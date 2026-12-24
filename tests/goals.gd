extends SceneTree
## Ghost, timed stretches, workouts and the FIT file.  godot --headless --path . -s tests/goals.gd
var failed := 0

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "" or DirAccess.dir_exists_absolute("user://rides"):
		print("Not started: this test needs an empty XDG_DATA_HOME of its own. Use tests/all.sh.")
		quit(1)
		return
	_run.call_deferred()

func _ride(main, watts: float) -> void:
	main.start_ride()
	main.sensors.sim_power = watts
	await process_frame
	var n := 0
	while main.state == main.State.RIDE and n < 60 * 3600:
		main._physics_process(1.0 / 60)
		n += 1

func _run() -> void:
	for id: String in Workout.LIST:
		var w := Workout.new(id, 200)
		if id == "ramp": continue
		var said := int(Workout.LIST[id][0].get_slice(" · ", 1))
		_check(absf(w.total / 60.0 - said) < 1.0, "%s takes %.1f minutes" % [Workout.LIST[id][0], w.total / 60.0])
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.load_route("res://routes/meadow_loop.gpx")
	await _ride(main, 200)
	_check(main.state == main.State.FINISH and not main.ghost.is_there(), "the first ride has no ghost")
	var slow: float = main.recorder.seconds
	await _ride(main, 260)
	_check(main.ghost.is_there() and absf(main.ghost.seconds - slow) < 0.1, "the second one meets the first")
	_check(main.ui.dialog_title.text.begins_with("New best"), "and beats it: " + main.ui.dialog_title.text)
	await _ride(main, 210)
	_check(main.ghost.seconds < slow and "Your best on this route" in main.ui.dialog_text.text, "a slower one keeps the best: %.1f, %.1f, now %.1f  %s" % [slow, main.ghost.seconds, main.recorder.seconds, main.ui.dialog_text.text.replace("\n", " | ")])
	main.start_ride()
	for i in 1200: main._physics_process(1.0 / 60)
	main._process(0.016)
	_check(main.ghost.bike.visible and main.ghost.time_at(main.ghost.at(12.5)) > 12.4, "the ghost rides ahead")
	main.to_menu()
	# workout
	UI.select(main.ui.workouts, "vo2")
	main.ui.ftp.value = 200
	main.load_route("res://routes/cloud_pass.gpx")
	main.start_ride()
	main.sensors.sim_power = 120
	await process_frame
	for i in 60: main._physics_process(1.0 / 60)
	_check(main.workout.active() and main.sensors.power == 90, "a workout sets the power: %d W" % main.sensors.power)
	main.toggle_pause()
	_check(main.sensors.erg_target == 0, "a pause releases it")
	main.resume()
	for i in 60 * 610: main._physics_process(1.0 / 60)
	main._update_display()
	_check(main.sensors.power == 230 and main.ui.meeting_title.text.begins_with("Hard 1/5"), "then the first hard one: " + main.ui.meeting_title.text)
	_check(main.group.stage == main.group.Stage.CHASE, "with somebody to catch")
	main.to_menu()
	UI.select(main.ui.workouts, "")
	# a stretch of the city
	if Streets.shared():
		var s := Stretches.new()
		s.reset("somebody")
		var a := Streets.project(51.24266, 6.75173)
		var b := Streets.project(51.24848, 6.76187)
		var way := (b - a).normalized()
		var over := func(speed: float) -> Array:
			var d := -200.0
			var t := 0.0
			while d < a.distance_to(b) + 200.0:
				s.step(a + way * d + way.orthogonal() * 9.0, d + 200.0, t)
				d += speed * 0.1
				t += 0.1
			return s.news.filter(func(n: Array) -> bool: return n[0] == "end" and n[1] == "Theodor-Heuss-Brücke")
		var first: Array = over.call(8.0)
		_check(first.size() == 1 and absf(first[0][2] - a.distance_to(b) / 8.0) < 2.0, "the bridge is timed: %.1f s" % first[0][2])
		s.reset("somebody")
		var second: Array = over.call(9.0)
		_check(second[0][3] == first[0][2] and Stretches.new()._times.get_value("somebody", "Theodor-Heuss-Brücke there") == second[0][2], "and the best time is kept")
		for l: Array in Stretches.LIST:
			for e in 2:
				var near: Array = Streets.shared().nearest(Streets.project(l[1 + 2 * e], l[2 + 2 * e]), float(l[6]), Vector2.ZERO, true)
				if near.is_empty() or near[0] < 0: _check(false, "%s begins away from any street" % l[0])
	var fit := DirAccess.get_files_at("user://rides/fit")
	_check(fit.size() == DirAccess.get_files_at("user://rides").size() and fit.size() > 0, "every ride is saved as FIT too")
	if fit.size() > 0:
		DirAccess.copy_absolute("user://rides/fit/" + fit[0], OS.get_environment("XDG_DATA_HOME") + "/ride.fit")
	main.free()
	quit(1 if failed else 0)

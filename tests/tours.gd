extends SceneTree
## Every tour in every length, with the land at its start, and the efforts.
## godot --headless --path . -s tests/tours.gd                all of it, a few minutes
## godot --headless --path . -s tests/tours.gd -- 1/3         every third tour, so that parts can run side by side; the efforts belong to part 1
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

func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.set_process(false)
	main.sensors.set_process(false)
	# tours
	_check(Tours.all().size() >= 8, "%d tours" % Tours.all().size())
	var asked := OS.get_cmdline_user_args()
	var part := (asked[0] if not asked.is_empty() else "1/1").split("/")
	for i in Tours.all().size():
		if i % part[1].to_int() != part[0].to_int() - 1: continue
		var id: String = Tours.all().keys()[i]
		var list := Tours.lengths(id)
		var good := list.size() >= 4
		for km: int in list:
			var t: Dictionary = Tours.all()[id].km[str(km)]
			if absf(t.m / 1000.0 - km) > km * 0.1: good = false
			var p := Vector2.ZERO
			for k in range(0, t.line.size(), 2): p += Vector2(t.line[k], t.line[k + 1])
			if p.distance_to(Vector2(t.line[0], t.line[1])) > 1.0: good = false
		main.set_length(20)
		main.load_route(Tours.PATH + id)
		var r: Route = main.route
		var lost := 0
		for s in r.track.seg: if s < 0: lost += 1
		_check(good and r.in_city and lost < r.pts.size() * 0.02, "%s: %s km, all end where they begin; %.1f km loaded, %d m up" % [Tours.all()[id].name, list, r.length / 1000.0, r.ascent])
	if part[0] == "1": _efforts(main)
	print("ALL TOUR CHECKS PASSED" if failed == 0 else "SOMETHING FAILED")
	main.free()
	quit(mini(failed, 1))

func _efforts(main) -> void:
	main.load_route(Tours.PATH + "bridges")
	main.set_length(10)
	_check(absf(main.route.length - 10000.0) < 1200.0 and main.ui.length_box.visible, "another length: " + main.ui.route_info.text.replace("\n", " | "))
	var dry := []
	for km: int in Tours.lengths("bridges"):
		var t := Tours.load_tour("bridges", km)
		var across := 0
		for i in range(1, t.pts.size()):
			if t.track.seg[i] >= 0 and t.track.bridge[i] and not t.track.bridge[i - 1]: across += 1
		if across < 2: dry.append(km)
	_check(dry.is_empty(), "every Rhine tour crosses bridges %s" % [dry])
	# efforts
	var means := []
	for e: String in Tours.EFFORTS:
		main.set_effort(e)
		var w := Workout.over(main.route, e, 200, 84.0)
		var sum := 0.0
		var at := 0.0
		var rising := true
		for s: Array in w.steps:
			sum += (s[2] + s[3]) / 2.0 * s[1]
			rising = rising and s[5].end > at
			at = s[5].end
		means.append(sum / w.total)
		_check(rising and absf(at - main.route.length) < 10.0, "%s: %d pieces, %d min, mean %d %% of the FTP" % [e, w.steps.size(), w.total / 60, sum / w.total * 100])
	_check(means[0] < means[1] and means[1] < means[2] + 0.02 and means[0] < means[3], "harder efforts ask for more")
	main.set_effort("hard")
	main.load_route("res://routes/oberkassel.gpx")
	main.start_ride()
	main.sensors.sim_power = 200
	var most := 0
	var guard := 0
	while main.state == main.State.RIDE and guard < 60 * 4000:
		main.sensors.power = main.workout.target() if main.workout.active() else 150
		main._physics_process(1.0 / 60)
		most = maxi(most, main.workout.target())
		guard += 1
	_check(main.state == main.State.FINISH and not main.workout.active() and most == 215, "a GPX route can be ridden hard too: at most %d W, %s" % [most, main.ui.dialog_text.text.replace("\n", " | ")])
	_check(main.logbook.rides[-1].plan == "tour-hard" and main.logbook.rides[-1].route != "", "the logbook knows the route and the effort")
	main.to_menu()

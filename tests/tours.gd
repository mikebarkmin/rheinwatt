extends SceneTree
## Tours and efforts, rides that survive a crash, the automatic pause, and workouts that adapt.
## godot --headless --path . -s tests/tours.gd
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

func _steps(main, seconds: float) -> void:
	for i in int(seconds * 60): main._physics_process(1.0 / 60)

## Pretends that a power meter is there: its values stay until they are changed.
func _meter(main, watts: float, rpm: float, heart := 0.0) -> void:
	for m: String in ["power", "cadence", "hr"]:
		main.sensors.sources[m] = "test"
		main.sensors._seen[m] = Time.get_ticks_msec() / 1000.0 + 1e6
	main.sensors.power = watts
	main.sensors.cadence = rpm
	main.sensors.heart = heart

func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.set_process(false)
	main.sensors.set_process(false)
	# tours
	_check(Tours.all().size() >= 8, "%d tours" % Tours.all().size())
	for id: String in Tours.all():
		var list := Tours.lengths(id)
		var good := list.size() >= 4
		for km: int in list:
			var t: Dictionary = Tours.all()[id].km[str(km)]
			if absf(t.m / 1000.0 - km) > km * 0.1: good = false
			var p := Vector2.ZERO
			for i in range(0, t.line.size(), 2): p += Vector2(t.line[i], t.line[i + 1])
			if p.distance_to(Vector2(t.line[0], t.line[1])) > 1.0: good = false
		main.set_length(20)
		main.load_route(Tours.PATH + id)
		var r: Route = main.route
		var lost := 0
		for s in r.track.seg: if s < 0: lost += 1
		_check(good and r.in_city and lost < r.pts.size() * 0.02, "%s: %s km, all end where they begin; %.1f km loaded, %d m up" % [Tours.all()[id].name, list, r.length / 1000.0, r.ascent])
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
	main.set_effort("")
	# automatic pause
	main.load_roam("Luegallee")
	main.start_ride()
	_meter(main, 180, 85)
	_steps(main, 30)
	_check(not main.resting and main.engine.speed > 5.0, "rides")
	_meter(main, 0, 0)
	_steps(main, 12)
	var clock: float = main.recorder.seconds
	_steps(main, 10)
	_check(main.resting and main.engine.speed < 0.01 and main.recorder.seconds == clock and absf(clock - 34.0) < 0.5, "stops with the pedals: %.1f s" % clock)
	_meter(main, 150, 80)
	_steps(main, 5)
	_check(not main.resting and main.recorder.seconds > clock + 4.0 and main.engine.speed > 1.0, "and goes on with them")
	main.ui.auto_rest.button_pressed = false
	_meter(main, 0, 0)
	_steps(main, 10)
	_check(not main.resting, "not if the rider does not want it")
	main.ui.auto_rest.button_pressed = true
	# drinks and pulse
	_meter(main, 170, 85, 140)
	main.recorder.seconds = 899.0
	main.voice.said.clear()
	main.ui.pulse_limit.value = 175
	_steps(main, 3)
	_check("Time for a drink." in main.voice.said, "a drink after a quarter of an hour")
	main.sensors.heart = 182
	_steps(main, 20)
	_check(main.voice.said.count("Pulse 182. Ease off.") == 1, "one warning about the pulse, not twenty")
	main.recorder = Recorder.new()
	Recorder.forget()
	main.to_menu()
	# a crash in free roam
	_check(Recorder.left_over().is_empty(), "nothing left over so far")
	main.load_roam("Luegallee")
	UI.select(main.ui.workouts, "sweetspot")
	main.start_ride()
	_meter(main, 160, 85, 130)
	_steps(main, 100)
	var there: Vector2 = main.route.lat_lon(main.engine.distance)
	var far: float = main.engine.distance
	var began: int = main.recorder.began
	_check(FileAccess.file_exists("user://rides/unfinished/about.txt"), "a ride is written down while it goes on")
	main.free()                                       # no goodbye
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.set_process(false)
	main.sensors.set_process(false)
	_check(not main.unfinished.is_empty() and main.ui.rescue.visible, "the next start finds it: " + main.ui.rescue.dialog_text.replace("\n", " | "))
	main._go_on()
	var now: Vector2 = main.route.lat_lon(main.engine.distance)
	_check(main.state == main.State.PAUSE and Streets.project(there.x, there.y).distance_to(Streets.project(now.x, now.y)) < 90.0, "goes on at the same place")
	_check(main.recorder.seconds > 85.0 and main.workout.id == "sweetspot" and main.workout.elapsed > 80.0 and main.recorder.began == began, "with clock and workout: %.0f s, %.0f s" % [main.recorder.seconds, main.workout.elapsed])
	main.resume()
	_meter(main, 160, 85, 130)
	_steps(main, 60)
	_check(main.recorder.metres() > far + 200.0, "and with the distance: %.0f m, then %.0f m" % [far, main.recorder.metres()])
	var back := 0.0                                   # the file of the ride has decimetres
	for i in range(1, main.recorder.track.size()): back = maxf(back, main.recorder.track[i - 1] - main.recorder.track[i])
	_check(back < 0.11, "which never goes back (%.2f m)" % back)
	main.free()                                       # and again: this time only save it
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.set_process(false)
	main.sensors.set_process(false)
	var before: int = main.logbook.rides.size()
	main._only_save()
	_check(main.logbook.rides.size() == before + 1 and Recorder.left_over().is_empty() and main.logbook.rides[-1].seconds > 140, "or saves it: %d s" % main.logbook.rides[-1].seconds)
	# a crash on a tour
	main.set_length(5)
	main.load_route(Tours.PATH + "home")
	main.set_effort("steady")
	main.start_ride()
	_meter(main, 200, 85)
	_steps(main, 200)
	far = main.engine.distance
	main.unfinished = Recorder.left_over()
	main.recorder = Recorder.new()
	main.state = main.State.MENU
	main._go_on()
	_check(main.route.name.begins_with("Oberkassel lap") and absf(main.engine.distance - far) < 120.0 and main.workout.id == "tour-steady", "a tour goes on where it was: %.0f of %.0f m" % [main.engine.distance, far])
	main.to_menu()
	# easier and harder
	var w := Workout.new("threshold", 200)
	w.step(1.0, 100)
	_check(w.turn(-1) and w.turn(-1) and is_equal_approx(w.ease, 0.94) and not Workout.new("ramp", 200).turn(1), "workouts can be turned down, tests cannot")
	var book := Logbook.new()
	book.who = "test"
	var ride := func(went: float, plan: String, ease: float) -> Dictionary: return {when = 1000 + book.rides.size() * 90000, seconds = 2700, metres = 1.0, climb = 0.0, even = 180.0, ftp = 200.0, real = true, plan = plan, did = "threshold", load = 60.0, best = {}, went = went, ease = ease, turned = 0}
	_check(book.level("threshold", 200) == 1.0, "begins at the plan")
	book.rides.append(ride.call(1.0, "threshold", 1.0))
	_check(book.level("threshold", 200) == 1.02, "a good one makes the next a little harder")
	book.rides.append(ride.call(0.88, "", 1.02))
	_check(book.level("threshold", 200) == 0.98 and book.level("threshold", 215) == 1.0 and book.level("vo2", 200) == 1.0, "a bad one easier; a new FTP starts again")
	# cadence and pulse
	w = Workout.new("force", 200)
	while w.rpm_goal() != Vector2i(55, 65): w.step(1.0, 100, 85)
	for i in 10: w.step(1.0, 165, 80)
	_check("55 to 65 rpm   slower" in w.note(165), "asks for slow legs: " + w.note(165))
	w = Workout.new("pulse", 200)
	while w.pulse_goal() == Vector2i.ZERO: w.step(1.0, 100, 85, 110)
	var asked := w.target()
	for i in 600: w.step(1.0, 130, 85, 104)
	var more := w.target()
	for i in 900: w.step(1.0, 130, 85, 148)
	_check(more > asked and w.target() < more - 10 and w.target() >= 90, "the power follows the pulse: %d, %d, %d W   %s" % [asked, more, w.target(), w.note(130)])
	# own workouts
	var id := OwnWorkouts.write("My <best> 4 x 4", [["Warm up", 600, .5, .75], [4, ["Hard", 240, 1.05, 1.05, {rpm = [85, 95]}], ["Easy", 180, .5, .5]], ["Cool down", 300, .55, .4]])
	w = Workout.new(id, 200)
	_check(OwnWorkouts.ids().has(id) and w.steps.size() == 10 and absf(w.total - 2580.0) < 1.0 and w.steps[1][5].rpm == [85, 95] and w.hard(1), "an own workout comes back: %s, %s" % [Workout.entry(id)[0], id])
	var f := FileAccess.open("user://other.zwo", FileAccess.WRITE)
	f.store_string('<workout_file><name>From elsewhere</name><workout><Warmup Duration="300" PowerLow="0.4" PowerHigh="0.7"/><SteadyState Duration="600" Power="0.9" Cadence="90"><textevent timeoffset="0" message="hi"/></SteadyState><FreeRide Duration="60"/></workout></workout_file>')
	f.close()
	id = OwnWorkouts.bring("user://other.zwo")
	w = Workout.new(id, 200)
	_check(w.steps.size() == 3 and w.label == "From elsewhere" and w.steps[1][2] == 0.9, "a .zwo file from elsewhere works")
	f = FileAccess.open("user://broken.zwo", FileAccess.WRITE)
	f.store_string("<workout_file><workout><SteadyState Duration='x'/>")
	f.close()
	_check(OwnWorkouts.bring("user://broken.zwo") == "", "a broken one is refused")
	# the spoken cues
	var voice := Voice.new()
	for tongue in Voice.recorded():
		voice.language = tongue
		var lost := PackedStringArray()
		var names := {}
		for k: String in Workout.LIST: for s: Array in Workout.new(k, 200).steps: names[s[0]] = true
		for n: String in names.keys() + ["Ramp", "Tempo", "Climb", "Steady", "As you like", "Hard"]: if not voice.has_piece(Voice.step_name(n)): lost.append(n)
		for k: String in ["last", "uneven", "well", "very", "done", "ridden", "paused", "going on", "drink", "ease off", "ahead"]: if not voice.has_piece(k): lost.append(k)
		for i in 700:
			for k: String in [Voice.watts(i), Voice.time(i * 13.0), Voice.far(i * 90.0), Voice.pulse(i), Voice.cadence(i), Voice.grade(i / 1000.0)]: if not voice.has_piece(k) and not k in lost: lost.append(k)
		for i in range(1, 25): if not voice.has_piece(Voice.resistance(i)): lost.append("r%d" % i)
		_check(lost.is_empty(), "every cue is recorded, %s %s" % [Voice.LANGUAGES[tongue], ", ".join(lost)])
		var one := voice.recording("w200")
		_check(one != null and one.get_length() > 0.4 and one.get_length() < 3.0, "and can be played")
	if "de" in Voice.recorded(): _check(voice.text_of(["threshold", Voice.turn("1/2"), Voice.watts(201), Voice.time(720), Voice.resistance(7), Voice.resistance(0)]) == "Schwelle. Nummer eins. 200 Watt. Für 12 Minuten. Widerstand 7.", "a whole sentence in German")
	_check(Voice.time(150) == "h2" and Voice.time(30) == "s30" and Voice.time(90) == "h1" and Voice.time(3600) == "m60" and Voice.far(2430) == "d2400" and Voice.turn("3/3") == "last" and Voice.turn("") == "", "numbers find their recording")
	voice.free()
	# the plan
	var plan := Plan.new()
	plan.who = "test"
	plan.begin(20000)
	var fine := true
	for goal: String in Plan.GOALS:
		for days: Array in [[2], [1, 3], [1, 3, 5], [0, 2, 4, 6], [1, 2, 3, 5, 6], [0, 1, 2, 3, 4, 5, 6]]:
			for hours: float in [2.0, 5.0, 9.0]:
				plan.goal = goal
				plan.days = days
				plan.hours = hours
				for n in 9:
					var list := plan.week(n)
					var last := -9
					if list.size() != days.size(): fine = false
					for o: Dictionary in list:
						if Workout.entry(o.workout).is_empty(): fine = false
						if Plan.is_hard(o.workout):
							if o.day - last == 1: fine = false
							last = o.day
	_check(fine, "plans have a workout for every day, and never two hard ones running")
	plan.goal = "fitness"
	plan.days = [1, 3, 5]
	plan.hours = 3.0
	var says := func(n: int) -> String: return ", ".join(plan.week(n).map(func(o: Dictionary) -> String: return "%s %s %d" % [Plan.day_name(o.day).left(2), o.workout, o.minutes]))
	for n in 4: print("      week %d: %s" % [n + 1, says.call(n)])
	var total := func(n: int) -> int: return plan.week(n).reduce(func(a: int, o: Dictionary) -> int: return a + o.minutes, 0)
	_check(total.call(0) >= 120 and total.call(3) < total.call(2), "three hours a week are about that, the fourth week is less")
	book.rides.clear()
	var tuesday := plan.start + 8
	_check(book.advice(tuesday, 0, plan)[0] == plan.at(tuesday, book, tuesday).workout, "the plan says what to do: %s" % [book.advice(tuesday, 0, plan)])
	_check(book.advice(tuesday + 1, 0, plan)[0] == "" and book.advice(tuesday, 1, plan)[0] == "easy", "a day off is one, and a bad night counts")
	var points := []
	for i in 3000: points.append([i, i * 8.0, 140, 85, 120 + i / 300, 8.0, 0.0, 40.0, 51.23 + i * 0.00001, 6.75])
	var one := Logbook.digest(points, tuesday * 86400 + 40000, 200, true, "endurance")
	_check(absf(one.beat - 1.12) < 0.05 and one.drift > 0.01 and one.drift < 0.06, "watts for each heartbeat: %.2f, %.1f %% less later on" % [one.beat, one.drift * 100])
	var zones: PackedInt32Array = main.ui.ride_page.time_in(points, 2, [100, 150, 200, 250])
	_check(zones == PackedInt32Array([0, 3000, 0, 0, 0]), "time in zones")
	# the pages
	main.logbook.add(Logbook.digest(points, 1700000000, 200, true, "endurance"))
	main.ui.ride_page.open(main.logbook, main.ui.zones)
	for i in main.logbook.rides.size(): main.ui.ride_page._show(main.logbook.rides[i])
	main.ui.ride_page.close()
	main.ui.plan_page.open(main.plan, main.logbook)
	main.ui.plan_page._switch()
	_check(main.plan.on and "Plan:" in main.ui.daily_line.text, "the menu shows the plan: " + main.ui.daily_line.text.replace("\n", " | "))
	main.ui.plan_page.close()
	main.ui.workout_page.open("", 200)
	main.ui.workout_page.title.text = "Five by three"
	main.ui.workout_page.refresh()
	main.ui.workout_page._save()
	_check(main.ui.workouts.get_selected_metadata() == "own:Five by three" and Workout.new("own:Five by three", 200).steps.size() == 12, "the editor saves a workout and picks it")
	main.start_ride()
	_check(main.workout.label == "Five by three", "and one can ride it")
	main.recorder = Recorder.new()
	main.to_menu()
	print("ALL TOUR CHECKS PASSED" if failed == 0 else "SOMETHING FAILED")
	main.free()
	quit(mini(failed, 1))

extends SceneTree
## Races, rivals with a memory, chases during intervals, ratings, resistance hints and the daily task.
## godot --headless --path . -s tests/rivals.gd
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
	_small_things()
	await _game()
	print("%d failed" % failed)
	quit(1 if failed else 0)

func _small_things() -> void:
	# chase
	for share: float in [1.0, 0.98, 0.9, 0.5]:
		var c := Chase.new()
		c.start(100.0, 200.0, 180.0)
		var at := 0.0
		for i in 1800:
			if c.step(0.1, 200.0 * share): at = i / 10.0
		_check(c.caught == (share >= 0.98) and (not c.caught or at > 165.0) and (c.caught or c.gap > 5.0), "%d %% of the target: %s" % [share * 100, "caught after %.0f s" % at if c.caught else "%.0f m missing" % c.gap])
	# ratings
	for v: Array in [[2.0, 2], [14.0, 1], [40.0, 0]]:
		var w := Workout.new("vo2", 200)
		var n := 0
		while w.ratings.is_empty():
			n += 1
			w.step(0.5, w.target() + (v[0] if n / 6 % 2 else -v[0]), 88.0)
		_check(w.ratings[0].grade == v[1] and absf(w.ratings[0].cadence - 88.0) < 0.1, "%.0f W off is %s" % [v[0], Workout.WORDS[w.ratings[0].grade]])
	var hard := 0
	var w := Workout.new("threshold", 200)
	for i in w.steps.size(): if w.hard(i): hard += 1
	_check(hard > 0 and not Workout.new("ramp", 200).hard(5), "tests are no chases, threshold has %d" % hard)
	# lever
	var cal = load("res://scripts/gr7_calibration.gd").new("user://test_gr7.cfg")
	for l in range(3, 9):
		for rpm: int in [80, 90]: cal.curves.set_value("bike", "%d_%d" % [l, rpm], [l * rpm * 0.35, l * rpm * 0.35 + 2.0, l * rpm * 0.35 - 2.0])
	_check(cal.suggest("bike", 180.0, 85.0)[0] == 6, "180 W at 85 rpm: %s" % [cal.suggest("bike", 180.0, 85.0)])
	_check(cal.suggest("bike", 600.0, 85.0).is_empty() and cal.suggest("bike", 180.0, 60.0).is_empty() and cal.suggest("other", 180.0, 85.0).is_empty(), "and nothing where it does not know")
	# daily
	var seen := {}
	for d in range(100, 112):
		var t := Daily.new()
		t.open("Tester", d)
		seen[t.task[0]] = true
		_check(not t.finished, "day %d: %s" % [d, t.task[1]])
		var half := t.add(t.task[0], t.task[2] * 0.5)
		t.save()
		t.open("Tester", d)
		_check(not half and t.done > 0.0 and t.add(t.task[0], t.task[2]) and not t.add(t.task[0], 1.0) and t.streak == d - 99, "done once, %d in a row" % t.streak)
	_check(seen.size() > 6, "%d different tasks" % seen.size())
	var late := Daily.new()
	late.open("Tester", 115)
	_check(late.streak == 0 and late.total == 12, "a gap ends the row")
	for d in 40:
		late.open("Tester", 200 + d, false)
		if late.task[4]: _check(false, "needs the city: " + late.task[1])
	# memory
	var r := Rivals.new()
	r.open("Tester")
	_check(r.words("Liv") == "", "strangers have nothing to say")
	r.sprinted("Liv", 3.2)
	r.open("Tester")
	_check(r.form("Liv") > 1.02 and r.of("Liv").won == 1 and r.words("Liv") != "", "Liv: " + r.words("Liv"))
	r.sprinted("Liv", -1.2)
	r.sprinted("Liv", -1.2)
	_check(r.form("Liv") < 1.0, "and gets easier after winning: " + r.words("Liv"))
	for i in 30: r.sprinted("Sam", 5.0)
	_check(r.form("Sam") == Rivals.FORM[1], "within limits")

## Rides a race with so much of the FTP, harder in the last 250 m.
func _race(main, share: float, end: float) -> Array:
	var engine := RideEngine.new()
	engine.mass = 84.0
	engine.distance = 300.0
	engine.speed = 8.0
	var race: Race = main.race
	var route: Route = main.route
	race._rng.seed = 5
	race.start(route, engine, 200.0)
	var shelter := 0.0
	var n := 0
	while race.on and n < 60 * 1500:
		if route is Roam: route.plan(engine.distance)
		engine.shelter = race.shelter(engine.distance)
		shelter += engine.shelter
		engine.limit = route.bend_limit(engine.distance, engine.speed)
		engine.step(200.0 * (end if race.left < 250.0 else share), route.grade_at(engine.distance), 1.0 / 60)
		race.step(route, engine, 1.0 / 60)
		n += 1
	var spread := []
	for r in race.riders: spread.append(engine.distance - r.engine.distance)
	print("      %3d %% then %3d %%: place %d after %.0f s, slipstream %.0f %%, others %s m behind" % [share * 100, end * 100, race.place_now, race.time, 100.0 * shelter / n, spread.map(func(x: float) -> int: return roundi(x))])
	return [race.place_now, n]

func _game() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.load_roam("Rotterdamer Straße")
	var easy := _race(main, 0.55, 0.55)
	var good := _race(main, 0.95, 1.5)
	var strong := _race(main, 1.35, 2.0)
	_check(easy[0] >= 8 and good[0] <= 7 and strong[0] <= 3, "places by strength: %d, %d, %d" % [easy[0], good[0], strong[0]])
	# in the game
	main.load_roam("Luegallee")
	main.start_ride()
	main.sensors.sim_power = 230
	await process_frame
	for i in 60 * 25: main._physics_process(1.0 / 60)
	main._race()
	_check(main.race.on and main.group.quiet, "a race begins")
	var before := Array(main.route._node)
	main.steer(1)
	_check(main.cue_text.begins_with("The way is set") and Array(main.route._node) == before, "the way is set")
	for i in 60 * 40: main._physics_process(1.0 / 60)
	main.shown_distance = main.engine.distance
	main._update_display()
	main._process(0.016)
	_check(" of 9" in main.ui.meeting_title.text and "to go" in main.ui.meeting_text.text, "the card: %s, %s" % [main.ui.meeting_title.text, main.ui.meeting_text.text])
	var clash := 0
	for i in 400:
		main._physics_process(1.0 / 60)
		main._process(1.0 / 60)
		if i < 120: continue
		for a in main.race.riders:
			for b in main.race.riders:
				if a.id < b.id and a.bike.visible and b.bike.visible and a.bike.position.distance_to(b.bike.position) < 0.45: clash += 1
	_check(clash < 300, "they hardly ride through each other: %.1f %% of the frames" % (clash / 2.8))
	var n := 0
	while main.race.on and n < 60 * 900:
		main._physics_process(1.0 / 60)
		n += 1
	_check(main.race.result != "" and main.group.memory.race().count == 4 and not main.group.quiet, "it ends: " + main.race.result)
	# an interval with somebody to catch
	main.to_menu()
	UI.select(main.ui.workouts, "vo2")
	main.load_roam("Luegallee")
	main.start_ride()
	await process_frame
	n = 0
	var saw := false
	while main.workout.ratings.is_empty() and n < 60 * 900:
		main._physics_process(1.0 / 60)
		if n % 6 == 0: main._process(0.1)
		if main.chase.on: saw = saw or main.ui.quarry != ""
		n += 1
	_check(saw and main.chase.caught and main.workout.ratings[0].grade == 2, "the interval has somebody to catch")
	main.toggle_pause()
	_check("Intervals" in main.ui.dialog_text.text and "oday" in main.ui.dialog_text.text, main.ui.dialog_text.text.replace("\n", " | "))
	main.queue_free()
	await process_frame

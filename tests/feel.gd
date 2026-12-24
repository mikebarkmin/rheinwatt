extends SceneTree
## How riding feels: ground, bends, slipstream and sound.  godot --headless --path . -s tests/feel.gd
var failed := 0

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void: _run.call_deferred()

func _flat_speed(change: Callable) -> float:
	var e := RideEngine.new()
	change.call(e)
	for i in 60 * 180: e.step(200.0, 0.0, 1.0 / 60)
	return e.speed * 3.6

func _run() -> void:
	var plain := _flat_speed(func(_e: RideEngine) -> void: pass)
	var loose := _flat_speed(func(e: RideEngine) -> void: e.crr += RideEngine.ROUGH[1])
	var behind := _flat_speed(func(e: RideEngine) -> void: e.shelter = 0.32)
	_check(plain - loose > 0.8 and plain - loose < 4.0, "gravel costs some speed: %.1f instead of %.1f km/h" % [loose, plain])
	_check(behind - plain > 2.0 and behind - plain < 6.0, "a wheel in front helps: %.1f instead of %.1f km/h" % [behind, plain])
	var group := preload("res://scripts/pace_group.gd")
	_check(group.shelter_behind(5.0) > 0.3 and group.shelter_behind(20.0) == 0.0 and group.shelter_behind(0.0) == 0.0 and group.shelter_behind(-5.0) == 0.0, "shelter only right behind somebody")
	var r := Route.new()
	r.load_gpx("res://routes/oberkassel.gpx")
	var e := RideEngine.new()
	var worst := 0.0
	var hard := 0.0
	var before := 0.0
	while e.distance < r.length - 10.0:
		e.limit = r.bend_limit(e.distance, e.speed)
		e.step(400.0, r.grade_at(e.distance), 1.0 / 60)
		hard = maxf(hard, before - e.speed)
		before = e.speed
		worst = maxf(worst, e.speed - maxf(e.limit, 0.0))
	_check(worst < 0.6, "never much too fast for a bend (%.2f m/s)" % worst)
	_check(hard * 60.0 < 4.5, "brakes gently (%.1f m/s2)" % (hard * 60.0))
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var s: Sound = main.sound
	for i in 60: s.update(0.1, true, 9.0, 0.0, 1, 0.0, false)
	_check(s.levels.tyre_loose > 0.4 and s.levels.tyre_asphalt < 0.01 and s.levels.freewheel > 0.4 and s.levels.chain < 0.01, "gravel crunches and the freewheel clicks when nobody pedals")
	for i in 60: s.update(0.1, true, 9.0, 90.0, 0, 0.0, false)
	_check(s.levels.tyre_loose < 0.01 and s.levels.freewheel < 0.01 and s.levels.chain > 0.1, "pedalling on asphalt: tyres and chain")
	for i in 60: s.update(0.1, false, 9.0, 90.0, 0, 0.0, false)
	_check(s.levels.wind < 0.01 and s.levels.chain < 0.01, "a pause is quiet")
	if Streets.shared():
		s.listen(Streets.shared(), Streets.project(51.2256, 6.7745))
		var town := s.urban
		s.listen(Streets.shared(), Streets.project(51.2560, 6.7180))
		_check(town > 0.7 and s.urban < 0.4, "the old town hums (%.2f), the Rhine meadows do not (%.2f)" % [town, s.urban])
	main.free()
	quit(1 if failed else 0)

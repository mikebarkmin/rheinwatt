extends SceneTree
## Trams, people, cars, cyclists and ships, and the time of day.  godot --headless --path . -s tests/life.gd
var failed := 0

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void: _run.call_deferred()

func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.set_physics_process(false)
	var net := Streets.shared()
	var life: Life = main.life
	life._rng.seed = 5
	var least := {"tram": INF, "car": INF, "bike": INF, "walk": INF}
	var met := {}
	var off := 0.0
	var wrong := 0
	var most := 0
	var leap := 0.0
	for place: String in ["Burgplatz", "Alt-Heerdt", "Luegallee"]:
		main.load_roam(place)
		main.start_ride()
		var d := 0.0
		var last := {}
		while d < 900.0:
			d += 0.28
			main.route.plan(d)
			if not main.route.closed_at(d).is_empty(): break
			life.update(0.04, net, main.route, d, true)
			var me: Vector3 = life._line(main.route, d) + Vector3(main.route.origin.x, 0, main.route.origin.y)
			for x: Array in [["tram", life.trams, 28], ["car", life.cars, 4], ["bike", life.bikes, 1]]:
				for m: Life.Mover in x[1]:
					met[m] = x[0]
					for k: int in range(0, x[2] + 1, 2):
						var p: Vector3 = m.path.at(m.s - k)
						if absf(p.y - me.y) < 3.0: least[x[0]] = minf(least[x[0]], Vector2(p.x - me.x, p.z - me.z).length())
					var here: Vector3 = m.parts[0].position
					if last.has(m): leap = maxf(leap, here.distance_to(last[m]) - m.speed * 0.04)
					last[m] = here
			for w in life.people:
				if absf(w.pos.y - me.y) < 3.0: least.walk = minf(least.walk, Vector2(w.pos.x - me.x, w.pos.z - me.z).length())
			most = maxi(most, life.people.size())
		for m: Life.Mover in life.trams:           # on rails
			var on := INF
			var p: Vector3 = m.path.at(m.s)
			for s in net.inside(Rect2(Vector2(p.x, p.z), Vector2.ZERO).grow(6.0)):
				if net.kind[net.sway[s]] in Life.RAILS: on = minf(on, Vector2(p.x, p.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), net.flat(net.sa[s]), net.flat(net.sb[s]))))
			off = maxf(off, on)
		for m: Life.Mover in life.cars:
			var s := m.path.seg
			if net.has_flag(s, Streets.ONEWAY) and net.sb[s] != m.path.node: wrong += 1
	var kinds := met.values()
	_check("tram" in kinds and "car" in kinds and "bike" in kinds, "trams, cars and cyclists turn up (%d, %d, %d)" % [kinds.count("tram"), kinds.count("car"), kinds.count("bike")])
	_check(kinds.count("car") <= 8, "but only few cars")
	_check(most > 15 and most <= Life.MOST, "people in the old town: up to %d" % most)
	_check(least.tram > 1.5 and least.car > 1.4 and least.bike > 0.8 and least.walk > 0.6, "nobody rides or walks into you: %s" % least)
	_check(off < 0.05, "trams stay on their rails (%.2f m)" % off)
	_check(wrong == 0, "no car against a one-way street")
	_check(leap < 0.4, "nothing jumps (%.2f m)" % leap)

	# both shipping lanes pass between the piers of the bridges
	var tight := INF
	var low := 0
	for i in life.stream.size() - 1:
		if life.stream[i + 1].y > life.stream[i].y + 0.001: low += 1
	for id: String in Landmarks.BRIDGES:
		var b: Dictionary = Landmarks.BRIDGES[id]
		if id in ["drehbruecke", "hafenbruecke"]: continue
		var a := Vector2(b.a[0], b.a[1])
		var u := (Vector2(b.b[0], b.b[1]) - a).normalized()
		for pier: float in b.piers:
			var p := a + u * pier
			for i in life.stream.size() - 1:
				var q := Vector2(life.stream[i].x, life.stream[i].z)
				var r := Vector2(life.stream[i + 1].x, life.stream[i + 1].z)
				var side := (r - q).orthogonal().normalized() * Life.LANE
				for s: float in [-1.0, 1.0]:
					tight = minf(tight, p.distance_to(Geometry2D.get_closest_point_to_segment(p, q + side * s, r + side * s)))
	_check(tight > 12.0, "ships pass the bridge piers with %.0f m to spare" % tight)
	_check(low == 0, "the Rhine flows downhill")
	main.load_roam("Burgplatz")
	life.update(0.1, net, main.route, 1.0, true)
	_check(life.ships.size() > 0, "ships near the old town: %d" % life.ships.size())

	# the sun over Düsseldorf, UTC
	var noon: Array = Daylight.sun_now(Time.get_unix_time_from_datetime_string("2026-06-21T11:33:00"))
	var winter: Array = Daylight.sun_now(Time.get_unix_time_from_datetime_string("2026-12-21T11:31:00"))
	var early: Array = Daylight.sun_now(Time.get_unix_time_from_datetime_string("2026-06-21T03:18:00"))
	_check(absf(noon[0] - 62.2) < 1.0 and absf(winter[0] - 15.3) < 1.0 and absf(early[0]) < 2.5 and early[1], "height of the sun: %.1f in summer, %.1f in winter, %.1f at sunrise" % [noon[0], winter[0], early[0]])
	_check(Daylight.outside(Time.get_unix_time_from_datetime_string("2026-12-21T23:00:00")).lamps > 0.95, "lamps on at midnight")
	_check(Daylight.outside(Time.get_unix_time_from_datetime_string("2026-06-21T11:00:00")).lamps == 0.0, "and off at noon")
	for mode: String in Daylight.MODES:
		main.set_time(mode)
		if main.world.daylight.mode != mode: failed += 1
	main.set_time("night")
	main._save_settings()
	main.set_time("day")
	main._load_settings()
	_check(main.world.daylight.mode == "night", "the time of day is remembered")
	for mode: String in Weather.MODES:
		main.set_season(mode)
		main._process(0.016)
		if main.world.weather.mode != mode: failed += 1
	main.set_season("christmas")
	main._save_settings()
	main.set_season("summer")
	main._load_settings()
	_check(main.world.weather.mode == "christmas", "the season too")
	var of := func(month: int, day: int) -> String: return Weather.of_day(int(Time.get_unix_time_from_datetime_dict({year = 2026, month = month, day = day, hour = 12, minute = 0, second = 0})))
	_check(of.call(12, 24) == "christmas" and of.call(1, 3) == "christmas" and of.call(10, 20) in ["autumn", "storm"] and of.call(7, 1) in ["summer", "rain"] and of.call(2, 5) in ["winter", "snow"] and of.call(4, 20) in ["spring", "rain"], "the calendar knows the seasons")
	var old_town := Streets.project(51.2262, 6.7737)
	main.world.weather.update(0.0, Vector3(old_town.x, 35.0, old_town.y), Vector2.ZERO, true)
	var hung: Array = main.world.weather._strings.values().filter(func(g: MeshInstance3D) -> bool: return g.mesh != null)
	var free := true
	for g: MeshInstance3D in hung:
		for side: float in [-1.0, 1.0]:
			var foot := g.transform * Vector3(side, 0, 0)
			for s in net.inside(Rect2(Vector2(foot.x, foot.z), Vector2.ZERO).grow(3.0)):
				if net.sride[s] == 1 and Geometry2D.get_closest_point_to_segment(Vector2(foot.x, foot.z), net.flat(net.sa[s]), net.flat(net.sb[s])).distance_to(Vector2(foot.x, foot.z)) < 1.5: free = false
	_check(hung.size() > 10 and free, "%d garlands in the old town, no post in the way" % hung.size())
	main.set_season("summer")
	_check(main.world.weather._strings.is_empty(), "and none in summer")
	main._leave()
	var day: Daylight = main.world.daylight
	var ahead := true
	for who: Cyclist in [main.rider] + main.group.bikes:
		if who.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("glow") and not n.name.begins_with("neon")).size() != 2: ahead = false
	_check(ahead, "every bicycle has a front and a rear lamp")
	day.update(0.1, Vector3.ZERO, Basis(), main.rider.front_lamp, Vector2.ZERO, true)
	_check(day.beam.visible and day.beam.global_position.z < -main.rider.kit.computer.x - 0.04 and day.beam.global_position.y < main.rider.kit.computer.y, "the light starts in front of the bike computer")
	var bright := 0
	for n: Node in main.rider.find_children("*", "MeshInstance3D", true, false):
		for k in (n as MeshInstance3D).mesh.get_surface_count():
			var m := (n as MeshInstance3D).get_surface_override_material(k) as ShaderMaterial
			if m and m.get_shader_parameter("backlight") != null: bright += 1
	_check(bright == 1, "the bike computer, and nothing else, has a backlight")
	print("SOMETHING FAILED" if failed else "ALL CHECKS PASSED")
	quit(1 if failed else 0)

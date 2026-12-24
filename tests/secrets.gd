extends SceneTree
## The hidden surprises: when they are there, that each can be seen from a street, and that finding them counts.  godot --headless --path . -s tests/secrets.gd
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
	var s: Secrets = main.secrets
	var dry := Weather.LOOKS["summer"]
	_check(Secrets.is_time("day", dry, 0.0) and not Secrets.is_time("day", dry, 1.0) and not Secrets.is_time("day", Weather.LOOKS["rain"], 0.0), "cartwheels by day and when it is dry")
	_check(Secrets.is_time("night", dry, 1.0) and Secrets.is_time("evening", dry, 0.45) and not Secrets.is_time("evening", dry, 1.0), "evening and night are told apart")
	_check(Secrets.is_time("christmas", Weather.LOOKS["christmas"], 1.0) and not Secrets.is_time("christmas", dry, 1.0) and Secrets.is_time("autumn", Weather.LOOKS["autumn"], 1.0), "sleigh at Christmas, lanterns in autumn")
	var close := []
	var in_lane := []
	var spots := {}
	for id: String in Secrets.LIST:
		if Secrets.LIST[id].has("at") and id not in ["duck", "monster", "ufo", "balloon", "lanterns", "gentleman"]: spots[id] = Secrets.LIST[id].reach
	for i in Secrets.GNOMES.size(): spots[Secrets.gnome(i)] = 16.0
	for id: String in spots:
		var p := s._spot(id)
		var ride := INF
		for k in net.inside(Rect2(p, Vector2.ZERO).grow(40.0)):
			var off := p.distance_to(Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[k]), net.flat(net.sb[k])))
			if net.sride[k] == 1: ride = minf(ride, off)
			if off < net.width[net.sway[k]] / 20.0 + (0.7 if id.begins_with("gnome") else 1.2): in_lane.append(id)
		if ride > float(spots[id]) - 1.0: close.append("%s %.0f m" % [id, ride])
	_check(close.is_empty(), "each can be found from a street one can ride %s" % [close])
	_check(in_lane.is_empty(), "none stands in the way %s" % [in_lane])
	main.life.net = net
	s.height = func(_p: Vector2) -> float: return 30.0
	var told := []
	s.found.connect(func(id: String) -> void: told.append(id))
	s.have = {}
	for id: String in Secrets.LIST:
		if Secrets.LIST[id].when == "never": continue
		var at: Array = Secrets.LIST[id].get("at", [51.2383, 6.7322])
		var node := net.start_near(s._spot(id) if Secrets.LIST[id].has("at") else Streets.project(at[0], at[1]))
		var route := Roam.new(net, node, "")
		var look: Dictionary = Weather.LOOKS[{"christmas": "christmas", "autumn": "autumn"}.get(Secrets.LIST[id].when, "summer")]
		var lamps: float = {"night": 1.0, "christmas": 1.0, "autumn": 1.0, "evening": 0.45}.get(Secrets.LIST[id].when, 0.0)
		main.life._speed = 7.0
		s.clear()
		for i in 700:
			s.update(0.1, net, route, 5.0, true, look, lamps, main.life)
			if s.have.has(id): break
		if id == "duck" or id == "monster":      # they are seen from the promenade, which may be further off than the first street
			_check(s._there.has(id), "%s is there" % id)
		else: _check(s.have.has(id), "found: %s" % Secrets.LIST[id].name)
		s.update(0.1, net, route, 5.0, true, look, 0.0 if lamps > 0.0 else 1.0, main.life)
		s._wait = 0.0
		s.update(0.1, net, route, 5.0, true, look, 0.0 if lamps > 0.0 else 1.0, main.life)
		if Secrets.LIST[id].when != "": _check(not s._there.has(id), "and gone at another time: %s" % id)
	s.clear()
	for i in Secrets.GNOMES.size(): s._find(Secrets.gnome(i))
	_check(s.have.has("gnomes") and told.count("gnomes") == 1, "all gnomes together are a secret of their own")
	main.load_roam("Helau!")
	_check(s.have.has("helau") and s.party > 0.0, "Helau")
	main.load_roam("Alaaf")
	_check(told.count("helau") == 1 and main.ui.route_info.text != "", "Alaaf is not for here")
	main.explorer.who = "secret tester"
	main.explorer.secrets = s.have
	main.explorer.save()
	var e := Explorer.new()
	e.open("secret tester")
	_check(e.secrets.size() == s.have.size() and e.secrets.has("ufo"), "kept from ride to ride")
	main.ui.explorer_page.open(main.explorer, Vector2.ZERO)
	main.ui.explorer_page.mystery.button_pressed = true
	await process_frame
	_check(main.ui.explorer_page.list.get_child_count() == Secrets.LIST.size() * 3, "the page lists them all")
	print("ALL PASSED" if failed == 0 else "%d FAILED" % failed)
	quit(failed)

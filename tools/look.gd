extends SceneTree
## Pictures for checking the map. Needs a display, for example
##   XDG_DATA_HOME=$(mktemp -d) gamescope --backend headless -W 1280 -H 720 -- godot --path . --audio-driver Dummy -s tools/look.gd -- ...
##   tour OUT_DIR "START" METRES STEP [SEED]   rides from START (street, "street, district" or "lat, lon"), prefers streets not seen yet, a picture every STEP metres
##   views OUT_DIR "lat, lon, height, heading, pitch" ...           free camera, the same numbers as in fly mode
##   gpx OUT_DIR FILE FROM TO STEP                                  along a recorded track
## LOOK=evening,autumn in the environment chooses the time of day and the season; without it the calendar does.
## A tour writes tour.json (metres, view, street) beside the pictures and adds its streets to review/seen/.

var main: Node
var net: Streets


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[1])
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	net = Streets.shared()
	var mood := OS.get_environment("LOOK").split(",")
	if mood.size() == 2:
		main.set_time(mood[0])
		main.set_season(mood[1])
	main.load_roam("Luegallee")
	if a[0] == "views":
		await _views(a[1], a.slice(2))
	elif a[0] == "gpx":
		main.ui.real.set_pressed_no_signal(true)
		main.load_route(a[2])
		await _ride(a[1], a[3].to_float(), minf(a[4].to_float(), main.route.length - 20.0), a[5].to_float(), {})
	else:
		seed(a[5].to_int() if a.size() > 5 else 1)
		var n := net.find(a[2])
		if n < 0:
			print("no such place: ", a[2])
			quit(1)
			return
		main._take_route(Roam.new(net, n, net.found), main.ROAM)
		await _ride(a[1], 10.0, a[3].to_float(), a[4].to_float(), _seen())
	quit()


func _seen() -> Dictionary:
	var seen := {}
	for f in DirAccess.get_files_at("res://review/seen"):
		for t in FileAccess.get_file_as_string("res://review/seen/" + f).split(",", false):
			seen[t.to_int()] = true
	return seen


func _ride(dir: String, from: float, to: float, step: float, seen: Dictionary) -> void:
	main.start_ride()
	main.set_physics_process(false)
	main.ui.visible = false
	main.group.visible = false
	var rows := []
	var mine := {}
	var d := from
	var next := from
	var asked := -1.0
	while d <= to:
		var r: Route = main.route
		if r is Roam:
			r.plan(d)
			var j: Dictionary = r.next_junction(d)
			if not j.is_empty() and j.arc != asked and j.arc < d + 150.0:
				asked = j.arc
				# the way with the most unseen street in its first metres, real streets before small paths
				var best: int = j.pick
				var most := -INF
				for i in j.options.size():
					var nodes: Array = Array(j.options[i].nodes)
					var worth := randf()
					for k in range(1, nodes.size()):
						for s in net.inside(Rect2(net.flat(nodes[k]), Vector2.ZERO).grow(1.0)):
							if net.sride[s] == 1 and nodes[k] in [net.sa[s], net.sb[s]] and nodes[k - 1] in [net.sa[s], net.sb[s]]:
								worth += (0.0 if seen.has(s) or mine.has(s) else 6.0) + (3.0 if net.kind[net.sway[s]] in range(2, 12) else 1.0 if net.kind[net.sway[s]] == 16 else 0.0)
						if k > 2:
							break
					if worth / mini(nodes.size(), 4) > most:
						most = worth / mini(nodes.size(), 4)
						best = i
				if best != j.pick:
					r.steer(d, best - j.pick)
					main._route_changed()
		var p3 := r.at(d, 0.0) + Vector3(r.origin.x, 0, r.origin.y)
		var ahead := r.at(d + 4.0, 0.0) - r.at(d, 0.0)
		var hit := net.nearest(Vector2(p3.x, p3.z), 8.0, Vector2(ahead.x, ahead.z).normalized(), true)
		if hit[0] >= 0:
			mine[hit[0]] = true
		if d >= next:
			next += step
			main.engine.distance = d
			main.engine.speed = 5.0
			await process_frame
			main.world.finish_loading(d)
			main.snap_camera = true
			if OS.has_environment("ABOVE"):      # from above, to see how the ridden road joins the others
				var eye := Camera3D.new()
				root.add_child(eye)
				eye.look_at_from_position(r.at(d + 6.0, 0.0) + Vector3.UP * 16.0, r.at(d + 7.0, 0.0), Vector3.UP)
				eye.make_current()
			await create_timer(0.25).timeout
			var file := "%03d.jpg" % rows.size()
			root.get_texture().get_image().save_jpg(dir + "/" + file, 0.88)
			var where: Array = main.world.place_at(d)
			var back := Vector2(p3.x, p3.z) - Vector2(ahead.x, ahead.z).normalized() * 7.0
			var m := Landmarks.to_map(back)
			rows.append({file = file, metres = roundi(d), street = where[2], district = where[0], town = where[1], kind = net.kinds[net.kind[net.sway[hit[0]]]] if hit[0] >= 0 else "",
				view = "%.6f, %.6f, %.1f, %.0f, -8" % [m.x, m.y, p3.y + 3.0, fposmod(rad_to_deg(atan2(ahead.x, -ahead.z)), 360.0)]})
		d += 6.0
	FileAccess.open(dir + "/tour.json", FileAccess.WRITE).store_string(JSON.stringify(rows, "\t"))
	if main.route is Roam:
		DirAccess.make_dir_recursive_absolute("res://review/seen")
		FileAccess.open("res://review/seen/%s.txt" % dir.trim_suffix("/").get_file(), FileAccess.WRITE).store_string(",".join(mine.keys()))
	print("%d pictures, %d of %d pieces of street were new" % [rows.size(), mine.keys().filter(func(s: int) -> bool: return not seen.has(s)).size(), mine.size()])


func _views(dir: String, codes: PackedStringArray) -> void:
	main.toggle_fly()
	main.fly.coloured = false
	main.fly._over.visible = false
	var n := 0
	for x in codes:
		if x == "colours":             # from here on with the streets one can ride in colour
			main.fly.coloured = true
			continue
		if not main.fly.go_to(x):
			print("no such place: ", x)
			continue
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 15000:
			await process_frame
			if Time.get_ticks_msec() - t0 > 800 and main.world.jobs.is_empty() and main.fly.jobs.is_empty() and main.world.town.is_idle():
				break
		await create_timer(0.4).timeout
		root.get_texture().get_image().save_jpg(dir + "/%02d.jpg" % n, 0.9)
		print("%02d.jpg  %s   %.2f million triangles" % [n, x, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
		n += 1

extends SceneTree
## How long the pictures take, and where they stand still. Needs a window and an empty XDG_DATA_HOME of its own:
##   godot --path . -s tools/speed.gd -- levels 1920x1080 "Luegallee" "Burgplatz"      what each graphics level costs at these places
##   godot --path . -s tools/speed.gd -- parts:low 1920x1080 "Luegallee"      what the parts of the picture cost at a level: each is taken away once
##   godot --path . -s tools/speed.gd -- ride 1920x1080 SECONDS METRES_A_SECOND "Luegallee" ...      the longest pictures on a ride from there
## Compare only numbers of one run: what else the computer does changes them all.
var main: Node
var fresh := []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if OS.get_environment("XDG_DATA_HOME") == "" or DirAccess.dir_exists_absolute("user://rides"):
		print("Not started: this needs an empty XDG_DATA_HOME of its own.")
		quit(1)
		return
	var size := a[1].split("x")
	root.size = Vector2i(size[0].to_int(), size[1].to_int())
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if a[0] == "levels": for place in a.slice(2): await _levels(place)
	elif a[0].begins_with("parts"): for place in a.slice(2): await _parts(place, a[0].get_slice(":", 1))
	else: for place in a.slice(4): await _ride(place, a[2].to_float(), a[3].to_float())
	main.queue_free()
	await process_frame
	quit()


func _start(place: String) -> void:
	main.to_menu()
	main.load_roam(place)
	main.start_ride()
	main.set_physics_process(false)
	main.engine.speed = 8.0


static func _middle(all: Array) -> float:
	all.sort()
	return all[all.size() / 2]


func _levels(place: String) -> void:
	_start(place)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var sums := {}
	for turn in 3:                         # one after the other, three times: so that a busy moment does not hit one level only
		for level: String in Graphics.ORDER:
			main.graphics.set_mode(level)
			main.world.finish_loading(main.engine.distance)
			for i in 40: await process_frame
			var all := [[], [], [], []]
			for i in 100:
				var from := Time.get_ticks_usec()
				await process_frame
				all[0].append((Time.get_ticks_usec() - from) / 1000.0)
				all[1].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				all[2].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
				all[3].append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			if not sums.has(level): sums[level] = []
			sums[level].append(all.map(_middle) + [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	for level: String in sums:
		for s: Array in sums[level]: print("%-14s %-7s picture %5.1f ms   graphics %5.1f   drawing %5.1f   scripts %4.1f   %5d calls   %.2f M triangles" % ([place, level] + s))


## Middle graphics and drawing time, calls and triangles over some pictures.
func _cost(n: int) -> Array:
	for i in 12: await process_frame
	var all := [[], []]
	for i in n:
		await process_frame
		all[0].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		all[1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
	return all.map(_middle) + [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6]


func _parts(place: String, level: String) -> void:
	_start(place)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	main.graphics.set_mode(level)
	main.world.finish_loading(main.engine.distance)
	main.set_process(false)                # nothing comes or goes meanwhile
	for i in 60: await process_frame
	var world: World = main.world
	var sorts := {}                        # name -> nodes
	var trees: Array = world.tree_mats
	for node: Node in world.chunks.values() + world.roads.values():
		for n: Node in node.find_children("*", "GeometryInstance3D", true, false):
			var m: Material = n.material_override
			var name := "trees" if m in trees else "houses" if m == world.facade_mat else "streets" if m in [world.road_mat, world.verge_mat] else "ground" if m is ShaderMaterial and m.shader == world.ground_mat.shader else "plants" if n is MultiMeshInstance3D else "other"
			if not sorts.has(name): sorts[name] = []
			sorts[name].append(n)
	sorts.landmarks = world.marks.values()
	if world.horizon: sorts.horizon = [world.horizon]
	sorts.life = [main.life]
	sorts.rider = [main.rider]
	sorts.sky = [world.backdrop]
	var inks := {}
	for n: Node in main.find_children("*", "GeometryInstance3D", true, false):
		for m: Material in [n.material_override] + (range(n.mesh.get_surface_count()).map(func(i: int) -> Material: return n.get_active_material(i)) if n is MeshInstance3D and n.mesh else []):
			if m and m.next_pass: inks[m] = m.next_pass
	var sun: DirectionalLight3D = world.daylight.sun
	var sharp: float = root.scaling_3d_scale
	var smooth := root.msaa_3d
	var ways := {}
	for name: String in sorts:
		var had: Array = sorts[name].filter(func(n: Node3D) -> bool: return n.visible)
		ways[name] = func(on: bool) -> void: for n: Node3D in had: n.visible = on
	ways.shadows = func(on: bool) -> void: sun.shadow_enabled = on
	ways.outlines = func(on: bool) -> void: for m: Material in inks: m.next_pass = inks[m] if on else null
	ways["smooth edges"] = func(on: bool) -> void: root.msaa_3d = smooth if on else Viewport.MSAA_DISABLED
	ways["half the lines"] = func(on: bool) -> void: root.scaling_3d_scale = sharp if on else sharp * 0.5
	ways["all 3D"] = func(on: bool) -> void: root.disable_3d = not on
	var whole := await _cost(60)
	print("%s, %s: graphics %.1f ms, drawing %.1f ms, %d calls, %.2f M triangles" % ([place, level] + whole))
	for name: String in ways:
		var saved := [[], [], [], []]
		for turn in 3:                     # with and without in turns
			var with: Array = await _cost(25)
			ways[name].call(false)
			var without: Array = await _cost(25)
			ways[name].call(true)
			for k in 4: saved[k].append(with[k] - without[k])
		print("    without %-15s graphics %+5.1f ms   drawing %+5.1f ms   %+5d calls   %+.2f M triangles" % ([name] + saved.map(func(x: Array) -> float: return -_middle(x))))
	main.set_process(true)


func _ride(place: String, seconds: float, speed: float) -> void:
	_start(place)
	main.engine.speed = speed
	var note := func(n: Node) -> void: fresh.append("%s<%s" % [n.get_class(), n.get_parent().name])
	node_added.connect(note)
	for i in 60: await process_frame
	var all := []
	var slow := []
	var begin := Time.get_ticks_usec()
	var last := begin
	while last - begin < seconds * 1e6:
		var dt := 0.016
		main.engine.distance += speed * dt
		if main.route is Roam: main.route.plan(main.engine.distance)
		fresh = []
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		all.append(ms)
		slow.append([ms, main.engine.distance, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, fresh.size(), fresh.slice(0, 6)])
		last = now
		if ms < 16.0: OS.delay_usec(int((16.0 - ms) * 1000.0))          # at the pace of a screen
		last = Time.get_ticks_usec()
	node_added.disconnect(note)
	slow.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	all.sort()
	print("%s: %d pictures, middle %.1f ms, 99 of 100 below %.1f, longest %.1f; over 25 ms %d, over 40 ms %d" % [place, all.size(), all[all.size() / 2], all[all.size() * 99 / 100], all[-1],
		all.filter(func(x: float) -> bool: return x > 25.0).size(), all.filter(func(x: float) -> bool: return x > 40.0).size()])
	for s: Array in slow.slice(0, 12): print("    %5.1f ms at %5.0f m, scripts %5.1f, %d new: %s" % s)

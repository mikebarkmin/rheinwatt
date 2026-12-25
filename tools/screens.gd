extends SceneTree
## Pictures of every page of the menu and of the ride display, with a made-up logbook:
##   godot --path . -s tools/screens.gd -- OUT_DIR WIDTHxHEIGHT LANGUAGE [PART,PART]
## Use an empty XDG_DATA_HOME of its own: it writes rides.
var main: Node
var out := ""


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "" or DirAccess.dir_exists_absolute("user://rides"):
		print("Not started: this needs an empty XDG_DATA_HOME of its own.")
		quit(1)
		return
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var size := a[1].split("x")
	root.size = Vector2i(size[0].to_int(), size[1].to_int())
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_language(a[2])
	var parts := a[3].split(",") if a.size() > 3 else PackedStringArray(["guide", "menu", "routes", "sensors", "zones", "outfit", "radio", "workouts", "ride", "workout", "race", "pause", "finish", "fly", "progress", "rides", "plan", "explorer"])
	for p in parts:
		if p == "progress": _logbook()
		await call("_" + p)
	main.queue_free()
	await process_frame
	quit()


func _shot(name: String, frames := 6) -> void:
	for i in frames: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.92)


## Twelve weeks of made-up rides.
func _logbook() -> void:
	seed(4)
	var now := int(Time.get_unix_time_from_system())
	for d in range(80, 0, -3):
		var points := []
		var watts := randf_range(130.0, 210.0)
		for i in randi_range(1500, 4000):
			var w := watts + 60.0 * sin(i / 200.0) + randf_range(-15.0, 15.0)
			points.append([i, i * 7.8, roundi(w), 86, roundi(95.0 + w * 0.28), 7.8, 0.01 * sin(i / 300.0), 40.0 + 12.0 * sin(i / 300.0), 51.2383 + 0.012 * sin(i / 500.0), 6.7322 + 0.02 * cos(i / 500.0)])
		var ride := Logbook.digest(points, now - d * 86400, 200.0, true, "sweetspot" if d % 4 == 0 else "")
		ride.route = "Free roam"
		if d == 2:
			ride.file = "2026-01-01T10-00-00.csv"
			DirAccess.make_dir_recursive_absolute("user://rides")
			var f := FileAccess.open("user://rides/2026-01-01T10-00-00.csv", FileAccess.WRITE)
			f.store_line(Recorder.HEADER)
			for p: Array in points: f.store_line("%d,%.1f,%d,%d,%d,%.2f,%.2f,%.1f,%.6f,%.6f" % [p[0], p[1], p[2], p[3], p[4], p[5] * 3.6, p[6] * 100.0, p[7], p[8], p[9]])
		main.logbook.add(ride)


func _guide() -> void:
	main.open_first_steps()
	for i in 3:
		await _shot("guide_%d" % i)
		main.ui.first_steps.next()


func _routes() -> void:
	DirAccess.copy_absolute("res://routes/oberkassel.gpx", "user://my own lap.gpx")
	DirAccess.copy_absolute("res://routes/rolling_hills.gpx", "user://holiday.gpx")
	main.ui.routes_page.open(main.ui.all_routes(), main.route_path, 20)
	await _shot("routes_tour")
	for f: String in ["holiday", "my own lap"]:
		main._open_track(ProjectSettings.globalize_path("user://%s.gpx" % f))
		await _shot("routes_" + f.left(2))
	main.ui.routes_page._ask()
	await _shot("routes_ask")
	main.ui.routes_page.sure.hide()
	main.ui.routes_page.close()


func _menu() -> void:
	main.load_route(Tours.PATH + Tours.all().keys()[0])
	for i in 3:
		main.ui.show_tab(i)
		await _shot("menu_%d" % i, 40)
	main.ui.tabs[2].scroll_vertical = 2000
	await _shot("menu_2b")
	main.last = {route = "roam", from = "Luegallee", km = 0, effort = "", workout = "vo2"}
	main._offer_again()
	main.ui.show_tab(0)
	await _shot("menu_again")
	main.load_roam("Luegallee")
	await _shot("menu_roam", 40)
	main.load_route("res://routes/rolling_hills.gpx")
	await _shot("menu_gpx", 40)


## Without starting the search: a picture must not wake anybody's sensors.
func _sensors() -> void:
	var menu: Node = main.ui.sensor_menu
	var spec := Sensors.spec_for("ble", ["gr7"], "Test", "ASSIOMA DUO 41234L with a long name of its own · E4:9F:80:12:34:56")
	main.sensors.devices["test"] = spec
	main.sensors.status["test"] = "Searching (Bluetooth)"
	menu.notice.text = "Wake your sensors, then scan or enter a device manually."
	menu.refresh()
	main.ui.menu.hide()
	menu.show()
	await _shot("sensors", 20)
	main.sensors.devices.clear()
	menu.refresh()
	menu.hide()
	main.ui.menu.show()


func _zones() -> void:
	main.ui._edit_zones()
	await _shot("zones")
	main.ui.zone_dialog.hide()


func _outfit() -> void:
	main.ui.outfit_button.pressed.emit()
	await _shot("outfit", 90)
	main.ui.wardrobe.close()


func _radio() -> void:
	main.ui.radio.open(true)
	await _shot("radio", 30)
	main.ui.radio.open(false)


func _workouts() -> void:
	main.ui.workout_page.open("sweetspot", 220)
	await _shot("workouts")
	main.ui.workout_page.close()


func _go(metres: float, seconds := 3.0) -> void:
	main.sensors.sim_power = 210
	main.start_ride()
	main.engine.distance = metres
	main.engine.speed = 8.0
	main.world.finish_loading(metres)
	await create_timer(seconds).timeout


func _ride() -> void:
	main.to_menu()
	main.load_roam("Luegallee")
	await _go(20.0)
	main.ui.wake()
	await _shot("ride_awake", 20)
	main.ui.awake = 0.0
	await create_timer(1.0).timeout
	await _shot("ride_roam")
	main.view = "first"
	await _shot("ride_first", 20)
	main.view = "third"


func _workout() -> void:
	main.to_menu()
	main.load_route(Tours.PATH + Tours.all().keys()[0])
	UI.select(main.ui.workouts, "vo2")
	await _go(900.0, 5.0)
	main.ui.wake()
	await _shot("ride_workout", 20)
	UI.select(main.ui.workouts, "")


func _race() -> void:
	main.to_menu()
	await _go(900.0, 1.0)
	main._race()
	await create_timer(2.0).timeout
	await _shot("race")


func _pause() -> void:
	if main.state != main.State.RIDE: await _go(1200.0)
	main.toggle_pause()
	await _shot("pause")


func _finish() -> void:
	main.to_menu()
	await _go(900.0, 0.5)
	main.set_physics_process(false)
	for i in 60 * 240: main._physics_process(1.0 / 60.0)      # four minutes at once
	main.set_physics_process(true)
	main.engine.distance = main.route.length - 7.0
	for i in 60:
		if main.state == main.State.FINISH: break
		await process_frame
	await _shot("finish", 30)


func _fly() -> void:
	main.to_menu()
	main.toggle_fly()
	await create_timer(3.0).timeout
	await _shot("fly")
	main.toggle_fly()


func _progress() -> void:
	main.ui.progress_button.pressed.emit()
	await _shot("progress")
	main.ui.progress_page.close()


func _rides() -> void:
	main.ui.ride_page.open(main.logbook, main.ui.zones)
	await _shot("rides")
	main.ui.ride_page.close()


func _plan() -> void:
	main.ui.plan_page.open(main.plan, main.logbook, main.ui.ftp.value)
	await _shot("plan")
	main.ui.plan_page.close()


func _explorer() -> void:
	main.ui.explorer_page.open(main.explorer, main._city_place() if main.world.town else Vector2.ZERO)
	await _shot("explorer", 30)
	main.ui.explorer_page.close()

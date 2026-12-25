extends SceneTree
## Own routes and riders: bringing a track along, seeing it, deleting it; renaming and deleting a rider.
##   godot --headless --path . -s tests/menu.gd      with an empty XDG_DATA_HOME of its own, the bin is in there too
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


func _start() -> Node:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	return main


func _run() -> void:
	var main := await _start()
	await _routes(main)
	main.free()
	main = await _start()
	_check(main.ui.all_routes().any(func(e: Array) -> bool: return e[0] == "user://routes/lap 2.gpx"), "a track brought along is there after a restart")
	await _riders(main)
	main.free()
	print("ALL MENU CHECKS PASSED" if failed == 0 else "SOMETHING FAILED")
	quit(mini(failed, 1))


func _routes(main: Node) -> void:
	var ui: UI = main.ui
	var page: Control = ui.routes_page
	var home := ProjectSettings.globalize_path("user://from outside")
	for d: String in ["a", "b"]: DirAccess.make_dir_recursive_absolute(home + "/" + d)
	DirAccess.copy_absolute("res://routes/oberkassel.gpx", home + "/a/lap.gpx")
	DirAccess.copy_absolute("res://routes/rolling_hills.gpx", home + "/b/lap.gpx")
	FileAccess.open(home + "/bad.gpx", FileAccess.WRITE).store_string("<gpx></gpx>")
	var many: int = ui.all_routes().size()
	main._open_track(home + "/a/lap.gpx")
	for i in 5: await process_frame
	_check(main.route_path == "user://routes/lap.gpx" and FileAccess.file_exists("user://routes/lap.gpx") and main.route.name == "Lap", "a track from outside is copied and taken: %s, %s" % [main.route_path, main.route.name])
	_check(main._bring(home + "/a/lap.gpx") == "user://routes/lap.gpx" and main._bring(home + "/b/lap.gpx") == "user://routes/lap 2.gpx", "the same file is kept once, another one of that name beside it")
	main._open_track(home + "/bad.gpx")
	for i in 5: await process_frame
	_check(main.route_path == "user://routes/lap.gpx" and not FileAccess.file_exists("user://routes/bad.gpx"), "a file without a track is not kept")
	ui.routes_button.pressed.emit()
	await process_frame
	_check(page.visible and page.pick == main.route_path and page.line.size() > 50 and page.in_city and not page.delete.disabled, "the page shows the route on the map: %s" % page.info.text)
	var box := Rect2(page.line[0], Vector2.ZERO)
	for p: Vector2 in page.line: box = box.expand(p)
	_check(Rect2(Vector2.ZERO, page.view.size).encloses(Rect2(page._at(box.position), box.size * page.zoom)), "all of it is in the picture")
	main._open_track(home + "/b/lap.gpx")
	await process_frame
	_check(page.visible and page.pick == "user://routes/lap 2.gpx" and not page.in_city and main.route_path == "user://routes/lap.gpx" and ui.routes.get_selected_metadata() == main.route_path, "a track opened there is only shown")
	page.show_route("roam")
	_check(page.delete.disabled and not page.ride.disabled and page.line.is_empty(), "free roam can't be deleted")
	var wrong := []
	for e: Array in ui.all_routes():
		if not e[0].begins_with(Tours.PATH): continue
		page.show_route(e[0])
		if page.line.size() < 20 or not page.delete.disabled: wrong.append(e[0])
	_check(wrong.is_empty(), "every tour has a picture and stays %s" % [wrong])
	page.show_route("user://routes/lap.gpx")
	page._ask()
	_check(page.sure.visible and page.title.text in page.sure.dialog_text, "it asks before deleting")
	page.sure.hide()
	page._delete()
	for i in 8: await process_frame
	_check(not FileAccess.file_exists("user://routes/lap.gpx") and FileAccess.file_exists(home + "/a/lap.gpx"), "the copy is gone, the file outside is untouched")
	_check(main.route_path != "user://routes/lap.gpx" and main.route != null and ui.routes.get_selected_metadata() == main.route_path, "another route is taken instead: " + main.route_path)
	_check(ui.all_routes().size() == many + 1 and not page.buttons.has("user://routes/lap.gpx") and page.pick == "user://routes/lap 2.gpx", "it has left both lists")
	page.close()
	main._save_settings()


func _riders(main: Node) -> void:
	var ui: UI = main.ui
	_check(ui.delete_rider.disabled and ui.rename_rider.disabled, "the only rider can't be deleted")
	ui.rider_name.text = "Anna"
	main._add_profile()
	_check(ui.own_name.text == "Anna" and not ui.delete_rider.disabled, "a new rider can")
	ui.ftp.value = 251
	main.logbook.add({when = 1000, seconds = 600, metres = 5000.0, load = 10.0, file = "x.csv"})
	main.plan.on = true
	main.plan.save() if main.plan.has_method("save") else main.plan.keep()
	Keep.store_data(Ghost.FOLDER + "/x.dat", {track = PackedFloat32Array([0, 1]), seconds = 1.0, rider = "Anna"})
	var book := Logbook.file_of("Anna")
	ui.own_name.text = "default"
	ui.own_name.text_changed.emit("default")
	ui.rename_rider.pressed.emit()
	_check(main.profiles[1].name == "Anna" and ui.rider_note.visible, "a name that somebody else has is refused")
	ui.own_name.text = " Änne [2] "
	ui.own_name.text_changed.emit(ui.own_name.text)
	_check(not ui.rename_rider.disabled and not ui.rider_note.visible, "typing makes the button ready")
	ui.rename_rider.pressed.emit()
	_check(main.profiles[1].name == "Änne (2)" and ui.riders.get_item_text(1) == "Änne (2)" and ui.rename_rider.disabled, "renamed")
	main._switch_profile(0)
	main._switch_profile(1)
	_check(main.logbook.who == "Anna" and main.logbook.title == "Änne (2)" and FileAccess.file_exists(book) and main.plan.on and ui.ftp.value == 251, "the logbook, the plan and the FTP are still theirs")
	ui.rider_name.text = "Anna"
	main._add_profile()
	_check(main.profiles.size() == 3 and main._key() == "Anna 2" and not main.plan.on, "a new Anna gets files of her own")
	main._delete_profile()
	_check(main.profiles.size() == 2 and FileAccess.file_exists(book), "deleting her leaves the files of the other")
	main._switch_profile(1)
	main._delete_profile()
	var plan := Keep.config("user://plan.cfg")
	_check(main.profiles.size() == 1 and ui.riders.item_count == 1 and main.profile_index == 0 and ui.delete_rider.disabled and ui.own_name.text == Lang.t("Default"), "deleted, the other one rides")
	_check(not FileAccess.file_exists(book) and not plan.has_section("Anna") and not FileAccess.file_exists(Ghost.FOLDER + "/x.dat"), "nothing is left of their files")
	ui.rider_name.text = "Anna"
	main._add_profile()
	_check(main.logbook.rides.is_empty() and not main.plan.on and ui.ftp.value == 200, "somebody of that name begins anew")
	main._delete_profile()
	var c := Keep.config(main.SETTINGS)
	_check(c.get_value("profiles", "riders").size() == 1, "the settings know it")

extends SceneTree
## What goes wrong at home: damaged files, a full disk, sensors that come and go, a closed lid.   godot --headless --path . -s tests/robust.gd
var failed := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: failed += 1


func _run() -> void:
	_files()
	_logbook()
	_recorder()
	_gpx()
	_sensors()
	await _game()
	print("OK" if failed == 0 else "%d FAILED" % failed)
	quit(1 if failed else 0)


func _spoil(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _files() -> void:
	var p := "user://keep/a.dat"
	_check(Keep.store_data(p, {a = 1}) and Keep.store_data(p, {a = 2}) and Keep.data(p) == {a = 2}, "data is kept")
	_spoil(p, "nonsense".to_utf8_buffer())
	_check(Keep.data(p) == {a = 1} and FileAccess.file_exists(p + ".damaged"), "a damaged file gives the version before, and is put aside")
	_spoil(p, PackedByteArray())
	_check(Keep.data(p) == {a = 1}, "so does an empty one")
	_check(Keep.data("user://keep/none.dat") == {}, "no file, no data")
	var f := FileAccess.open("user://keep/old.dat", FileAccess.WRITE)
	f.store_var({rides = [1, 2]})
	f.close()
	_check(Keep.data("user://keep/old.dat") == {rides = [1, 2]}, "files of older versions are read")
	var c := ConfigFile.new()
	c.set_value("ride", "km", 10)
	Keep.store_config(c, "user://keep/s.cfg")
	c.set_value("ride", "km", 20)
	Keep.store_config(c, "user://keep/s.cfg")
	_spoil("user://keep/s.cfg", "[ride\nkm=]]]".to_utf8_buffer())
	_check(Keep.config("user://keep/s.cfg").get_value("ride", "km", 0) == 10, "damaged settings give those before")
	c.set_value("ride", "km", "many")
	_check(Keep.value(c, "ride", "km", 5) == 5 and Keep.fit(3, 1.0) is float and Keep.fit(NAN, 1.0) == 1.0, "values of another kind are not taken")
	if OS.execute("ln", ["-s", "/dev/full", ProjectSettings.globalize_path("user://keep/full.dat.new")]) == 0:
		Keep.store_data(p, {a = 3})
		DirAccess.copy_absolute(p, "user://keep/full.dat")
		_check(not Keep.store_data("user://keep/full.dat", {a = 4}) and Keep.trouble != "" and Keep.data("user://keep/full.dat") == {a = 3}, "a full disk costs nothing that was there")


func _logbook() -> void:
	var good := Logbook.digest([[0, 0.0, 200, 90, 120, 8.0, 0.0, 40.0, 51.2, 6.7], [1, 8.0, 200, 90, 120, 8.0, 0.0, 40.0, 51.2, 6.7]], 1700000000, 200.0, true)
	Keep.store_data(Logbook.file_of("X"), {rides = [good, "rubbish", {when = "yesterday"}, {when = 1700086400, seconds = "x"}, null], asked_old = 5})
	var b := Logbook.new()
	b.open("X")
	_check(b.rides.size() == 2 and b.rides[1].seconds == 0 and b.record(5) == 0.0 and b.weeks(12, Logbook.day_of(1700086400)).size() == 12, "a logbook with rubbish in it opens: %d rides" % b.rides.size())
	_check(Logbook.when_of("holiday.csv") == 0, "files with other names do not disturb")


func _recorder() -> void:
	var r := Recorder.new()
	for i in 30:
		r.rows.append("%d,1,200,90,120,30,0,40,51.2,6.7" % i)
		r.points.append([i, i * 8.0, 200, 90, 120, 8.0, 0.0, 40.0, 51.2, 6.7])
		r.track.append(i * 8.0)
	r.seconds = 30.0
	_spoil("user://rides", "in the way".to_utf8_buffer())          # nothing can be written in this folder
	_check(r.save() == "" and r.failed, "a ride that cannot be saved says so")
	DirAccess.remove_absolute("user://rides")
	_check(r.save() != "" and not r.failed and Logbook.read(r.file).size() == 30, "and can be saved again")
	DirAccess.make_dir_recursive_absolute(Recorder.UNFINISHED)
	_spoil(Recorder.UNFINISHED + "/ride.csv", "x".to_utf8_buffer())
	for text: String in ["", "{", "[1, 2]", "{\"began\": 3}"]:
		_spoil(Recorder.UNFINISHED + "/about.txt", text.to_utf8_buffer())
		_check(Recorder.left_over() == {}, "a damaged unfinished ride is left alone: “%s”" % text)
	Recorder.forget()


func _gpx() -> void:
	var whole := FileAccess.get_file_as_string("res://routes/rolling_hills.gpx")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bad := 0
	var read := 0
	var texts := ["", "<gpx>", "<gpx><trk><trkseg></trkseg></trk></gpx>", "not xml at all", "<gpx><trkpt lat=\"51\" lon=\"6\"/></gpx>",
		"<gpx><trk><trkseg>" + "<trkpt lat=\"51.2\" lon=\"6.7\"><ele>40</ele></trkpt>".repeat(50) + "</trkseg></trk></gpx>",
		"<gpx><trk><trkseg>" + "<trkpt lat=\"nan\" lon=\"inf\"><ele>x</ele></trkpt>".repeat(50) + "</trkseg></trk></gpx>",
		"<gpx><trk><trkseg><trkpt lat=\"51.2\" lon=\"6.7\"/><trkpt lat=\"-51.2\" lon=\"-176.7\"/></trkseg></trk></gpx>"]
	for i in 12: texts.append(whole.left(rng.randi_range(200, whole.length())))
	for i in 12:
		var bytes := whole.to_utf8_buffer()
		for k in 60: bytes[rng.randi_range(0, bytes.size() - 1)] = rng.randi_range(33, 126)
		texts.append(bytes.get_string_from_ascii())
	for t: String in texts:
		_spoil("user://bad.gpx", t.to_utf8_buffer())
		var r := Route.new()
		if r.load_gpx("user://bad.gpx") != "": continue
		read += 1
		for d: float in [0.0, r.length * 0.5, r.length]:
			if r.pts.size() < 8 or not r.at(d).is_finite() or not is_finite(r.grade_at(d)) or absf(r.grade_at(d)) > 0.5 or r.length < 1.0 or r.length > 2e6: bad += 1
		if bad > 0: print("      ", r.pts.size(), " points, ", r.length, " m: ", t.left(80))
	_check(bad == 0, "%d damaged tracks: %d can still be ridden, the others are refused" % [texts.size(), read])


func _sensors() -> void:
	var s := Sensors.new()
	s.devices = {b = Sensors.spec_for("ble", ["power"], "X", "Meter")}
	s._lose("gone")
	var first := s._again_at - s._now()
	s._lose("gone")
	var second := s._again_at - s._now()
	for i in 10: s._lose("gone")
	_check(first > 2.0 and second > first * 1.8 and s._again_at - s._now() <= 60.5 and s.status.b == "gone", "a bridge that ends is started again, less and less often")
	s.free()


func _game() -> void:
	_spoil("user://settings.cfg", "[profiles]\nriders=[\"rubbish\", {\"name\": \"Eva\", \"ftp\": \"much\", \"zones\": 7, \"sources\": {\"power\": \"b\"}, \"devices\": {\"b\": {\"radio\": \"none\", \"kinds\": [\"power\"], \"wanted\": \"\", \"label\": \"Meter\"}}}]\nactive=99\n[ride]\nroute=17\ntour_km=\"far\"\nvolume=[]\nseason=\"monsoon\"\neffort=\"mad\"\n".to_utf8_buffer())
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_check(main.profiles.size() == 1 and main.profiles[0].name == "Eva" and main.route != null and main.ui.ftp.value == 200, "starts with nonsense in the settings: %s, %s" % [main.profiles[0].name, main.route.name])
	main.set_physics_process(false)
	main.sensors.set_process(false)
	main.load_route("res://routes/rolling_hills.gpx")
	main.start_ride()
	var ride := func(seconds: float, watts: float) -> void:
		for i in int(seconds * 60.0):
			if watts >= 0.0: main.sensors._record({sensor = "b", power = watts, cadence = 85.0})
			main.sensors._update_values(1.0 / 60.0)
			main._physics_process(1.0 / 60.0)
	main.sensors.sources = {power = "b", cadence = "b", hr = "off", resistance = "off"}
	ride.call(60.0, 200.0)
	var far: float = main.engine.distance
	var time: float = main.recorder.seconds
	_check(far > 200.0 and not main.resting, "rides with a sensor: %.0f m" % far)
	main.sensors.readings.b.power_at -= 10.0
	main.sensors.readings.b.cadence_at -= 10.0
	ride.call(30.0, -1.0)
	main._update_cue()
	_check(main.resting and main.recorder.seconds < time + 5.0 and "No signal" in main.ui.cue.text, "the signal is lost: the clock waits, “%s”" % main.ui.cue.text)
	ride.call(20.0, 200.0)
	_check(not main.resting and main.engine.distance > far + 50.0, "it returns: the ride goes on")
	main.wall -= 3600.0
	main._process(0.016)
	_check(main.state == main.State.PAUSE and "asleep" in main.ui.dialog_text.text, "after a sleep the ride is paused")
	main.resume()
	main._process(9000.0)
	_check(main.state == main.State.RIDE and main.rider.position.is_finite(), "a long step in time does no harm")
	_cool(main)
	main.toggle_pause()
	_check(main._scene() == "still", "a pause needs few pictures")
	_spoil_folder("user://rides")
	main.end_ride()
	_check(main.ui.save_button.visible and "could not be saved" in main.ui.gold.text, "a full disk is told at the end")
	_restore_folder("user://rides")
	main._save_again()
	_check(not main.ui.save_button.visible and main.recorder.file != "" and FileAccess.file_exists("user://rides/" + main.recorder.file), "and the ride is saved at the second try")
	main.to_menu()
	_check(main.last.route == "res://routes/rolling_hills.gpx" and not main.ui.again_button.visible, "the last ride is known")
	main.set_effort("steady")
	_check(main.ui.again_button.visible, "with another choice it is offered: " + main.ui.again_button.text.replace("\n", " | "))
	main.queue_free()
	await process_frame


## The computer rests where nobody needs the pictures.
func _cool(main: Node) -> void:
	_check([60.0, 120.0, 144.0, 90.0, -1.0].map(func(hz: float) -> int: return Graphics.limit(hz, "60")) == [0, 60, 72, 0, 60], "at most about 60 pictures a second on any screen")
	_check([60.0, 144.0, 50.0].map(func(hz: float) -> int: return Graphics.limit(hz, "30")) == [30, 29, 25] and Graphics.limit(144.0, "screen") == 0, "or 30, or as many as the screen shows")
	var g: Graphics = main.graphics
	_check(main._scene() == "ride", "a ride gets all pictures")
	g._touched = 0.0
	g.pace(0.1, "menu")
	var menu := Engine.max_fps
	g.pace(0.1, "page")
	_check(menu <= Graphics.MENU and Engine.max_fps == Graphics.PAGE and root.disable_3d, "few in the menu; behind a full page no land is drawn")
	g._touched = 1.0
	g.pace(0.1, "page")
	_check(Engine.max_fps == Graphics.limit(DisplayServer.screen_get_refresh_rate(), g.rate), "all of them while a key or the mouse is used")
	g.pace(0.1, "ride")
	_check(not root.disable_3d, "and the land is back for the ride")
	Engine.max_fps = 0


func _spoil_folder(path: String) -> void:
	if DirAccess.dir_exists_absolute(path): DirAccess.rename_absolute(path, path + "_aside")
	_spoil(path, "in the way".to_utf8_buffer())


func _restore_folder(path: String) -> void:
	DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(path + "_aside"): DirAccess.rename_absolute(path + "_aside", path)

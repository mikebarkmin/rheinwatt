extends SceneTree
## Whole-game checks without a window:  godot --headless --path . -s tests/ride.gd
var failed := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1


func _init() -> void:
	# it saves rides and riders, so it must never see the real ones
	if OS.get_environment("XDG_DATA_HOME") == "" or DirAccess.dir_exists_absolute("user://rides"):
		print("Not started: this test needs an empty XDG_DATA_HOME of its own. Use tests/all.sh.")
		quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)   # this test does the stepping
	main.load_route("res://routes/rolling_hills.gpx")
	main.start_ride()
	main.sensors.sim_power = 250
	await process_frame
	for i in 600: main._physics_process(1.0 / 60)
	main.toggle_pause()
	var held: float = main.engine.distance
	for i in 60: main._physics_process(1.0 / 60)
	check(held > 20 and main.engine.distance == held, "pause stops the ride")
	main.resume()
	var steps := 0
	while main.state == main.State.RIDE and steps < 60 * 3600:
		main._physics_process(1.0 / 60)
		steps += 1
	check(main.state == main.State.FINISH, "rides to the finish (%s)" % main.ui.dialog_text.text.get_slice("\n", 0))
	var dir := "user://rides/"
	var files := DirAccess.get_files_at(dir)
	check(files.size() == 1, "saves exactly one ride")
	var lines := FileAccess.get_file_as_string(dir + files[-1]).strip_edges().split("\n") if files.size() else PackedStringArray()
	check(absi(lines.size() - 1 - ceili(main.recorder.seconds)) <= 1, "one CSV row per second (%d)" % (lines.size() - 1))
	check(lines.size() > 1 and lines[-1].split(",").size() == lines[0].split(",").size(), "CSV columns match the header")
	main.start_ride()
	check(main.engine.distance == 0.0 and main.engine.speed == 0.0 and main.recorder.seconds == 0.0, "restart begins from zero")
	main.to_menu()
	main.ui.ftp.value = 240
	main.start_ride()
	var g = main.group
	check(g.bikes.size() == 3 and g.target() == 144, "three companions scale to rider FTP")
	for label in ["Lv 1  ·  Mika  ·  60%", "Lv 2  ·  Liv  ·  75%", "Lv 3  ·  Sam  ·  90%"]:
		main._update_display()
		check(main.ui.choose_pace.text.begins_with(label), "selector shows " + label)
		main.ui.choose_pace.pressed.emit()
	main.ui.choose_pace.pressed.emit()
	main._sprint()
	check(g.stage == g.Stage.ALONE and not g.racing and not g.bikes.any(func(b): return b.visible), "nobody there at first, nobody to race")
	var until := func(stage: int, seconds: int) -> bool:
		for i in seconds * 60:
			if g.stage == stage: return true
			main._physics_process(1.0 / 60)
		return g.stage == stage
	check(until.call(g.Stage.AHEAD, 180) and g.crew == [1] and g.gaps[1] > 100.0, "somebody comes into view after a while")
	check(until.call(g.Stage.MEETING, 120) and g.met == 1 and g.words != "", "you catch up and are greeted")
	main._update_display()
	check(main.ui.meeting_title.text.contains(g.words), "the card shows the greeting")
	main.ui.awake = 0.0
	main.ui.slider_awake = 0.0
	for i in 30: main.ui._process(0.1)
	check(main.ui.controls.all(func(c): return not c.visible) and not main.ui.slider_box.visible, "buttons fade away while riding")
	var motion := InputEventMouseMotion.new()
	main.ui._input(motion)
	for i in 5: main.ui._process(0.1)
	check(main.ui.controls.all(func(c): return c.visible), "moving the mouse brings them back")
	check(until.call(g.Stage.PARTING, 25), "without an answer they let you go")
	check(until.call(g.Stage.ALONE, 60) and g.selected == 2 and g.ahead > 800.0, "then you ride alone, and it is somebody else's turn")
	g.selected = 1
	main.ui.follow.pressed.emit()
	check(until.call(g.Stage.MEETING, 60), "Liv comes when called")
	main.engine.distance = 1500.0
	main.ui.follow.pressed.emit()
	check(g.following and main.sensors.power == 180 and g.challenge() == 300, "Liv follows profile power")
	main.toggle_pause()
	check(not g.following and main.sensors.power == 250, "pause restores simulated power")
	main.resume()
	check(g.stage == g.Stage.MEETING, "a pause does not send them away")
	main._follow()
	main.ui.sprint.pressed.emit()
	var ahead: float = g.gaps[g.selected]
	for i in 600:
		main._physics_process(1.0 / 60)
		if not g.lining_up: break
	check(main.engine.distance + g.gaps[g.selected] >= ahead - 0.1, "opponent coasts into a rolling start")
	check(g.racing and not g.following and main.sensors.erg_target == 0, "sprint releases ERG")
	for i in 1090: main._physics_process(1.0 / 60)
	check(not g.racing and g.result.begins_with("Liv wins"), "lower power loses the sprint")
	main.sensors.sim_power = 400
	main._sprint()
	for i in 1090: main._physics_process(1.0 / 60)
	check(g.result.begins_with("You win"), "higher power wins the sprint")
	main._follow()
	main.to_menu()
	check(g.won == 1 and g.sprints == 2, "sprints are counted")
	check(main.sensors.erg_target == 0 and not g.visible, "menu releases ERG and hides cyclists")
	main.load_route("res://project.godot")
	check(main.route.length > 5000 and "project.godot" in main.ui.route_info.text, "a bad file keeps the old route and says why")

	var ui = main.ui
	ui._edit_zones()
	ui.zone_fields.power[0].text = "150"
	ui._save_zones()
	check(ui.zone_dialog.visible and ui.zones == UI.DEFAULT_ZONES, "rejects equal zone thresholds")
	ui.zone_fields.power[0].text = "120"
	ui.zone_fields.heart[3].text = "175"
	ui._save_zones()
	var settings := ConfigFile.new()
	check(settings.load(main.SETTINGS) == OK and settings.get_value("profiles", "riders")[0].zones == ui.zones, "zone edits persist immediately")
	ui.set_tile("power", "120")
	ui.set_tile("heart", "174")
	check(ui.zone_bars.power.unit.text.ends_with("Z2") and ui.zone_bars.heart.unit.text.ends_with("Z4"), "zone boundaries use inclusive lower limits")
	ui.set_tile("heart", "--")
	check(not "Z" in ui.zone_bars.heart.unit.text, "no zone without a reading")

	# sensor messages, sent the way the bridge sends them
	var s = main.sensors
	var menu = main.ui.sensor_menu
	s.load_profile({"power": "assioma", "meters": {"assioma": "Pedal A"}, "gr7": true, "gr7_id": "JFICcycle", "hr": "ble"})
	s.devices.second = Sensors.spec_for("ant", ["power"], "999", "Pedal B")
	main.ui.rider_name.text = "Second"
	main._add_profile()
	check(s.sources.power == "sim" and s.devices.is_empty(), "new rider starts independently")
	check(ui.ftp.value == 200, "new rider starts with default FTP")
	check(ui.zones == UI.DEFAULT_ZONES, "new rider has independent zones")
	main._switch_profile(0)
	check(ui.ftp.value == 240, "restores rider FTP")
	check(ui.zones.power[0] == 120 and ui.zones.heart[3] == 175, "restores both sets of zones")
	check(s.devices.power.wanted == "Pedal A" and s.sources.resistance == "gr7", "restores pedal power with GR7 resistance")
	menu.show()
	await process_frame
	check(menu.selectors.power.item_count == 5 and menu.selectors.resistance.item_count == 2 and menu.selectors.hr.item_count == 3, "menu lists compatible sources for each metric")
	check(menu.get_child(0).get_child(0).size.y <= 720, "sensor menu fits the viewport")
	menu._found([{"name":"JFICcycle","address":"AA","kinds":["gr7"]}], "")
	check(menu.nearby.get_selected_metadata().wanted == "AA", "Bluetooth scan identifies a device by address")
	var port := 47900
	while s._udp.bind(port, "127.0.0.1") != OK: port += 1
	var out := PacketPeerUDP.new()
	out.set_dest_address("127.0.0.1", port)
	for m in ['{"sensor":"power","power":222,"cadence":91}', '{"sensor":"hr","hr":140}', 'garbage', '{"sensor":"nope","status":1}']:
		out.put_packet(m.to_utf8_buffer())
	var bike := '{"sensor":"gr7","bike_id":"test","power":333,"cadence":77,"resistance":5}'.to_utf8_buffer()
	out.put_packet(bike)
	await create_timer(0.3).timeout
	check(s.resistance == 5 and s.power == 222 and s.cadence == 91, "GR7 cannot overwrite Assioma watts or cadence")
	check(s.power == 222 and s.cadence == 91 and s.heart == 140, "receives power, cadence and heart rate")
	out.put_packet('{"sensor":"second","power":180,"cadence":84}'.to_utf8_buffer())
	await create_timer(0.1).timeout
	for metric in ["power", "cadence"]:
		var choice: OptionButton = menu.selectors[metric]
		for i in choice.item_count:
			if choice.get_item_metadata(i) == ("second" if metric == "power" else "gr7"):
				choice.select(i)
				choice.item_selected.emit(i)
	check(s.power == 180 and s.cadence == 77 and s.heart == 140 and s.resistance == 5, "independent menu assignments use cached live readings")
	s.assign("power", "power")
	s.assign("cadence", "power")
	menu.close()
	check(not s.is_lost("power"), "live sensor is not reported lost")
	await create_timer(2.0).timeout
	check(s.power == 222, "holds the last value through a short gap")
	out.put_packet(bike)
	await create_timer(1.2).timeout
	check(s.power == 0 and s.heart == 0 and s.is_lost("power"), "then drops to zero and reports the loss")
	check(s.resistance == 5 and s.power == 0, "no fallback to GR7 on pedal dropout")
	s.assign("power", "gr7")
	s.assign("cadence", "gr7")
	out.put_packet(bike)
	out.put_packet('{"sensor":"power","power":444,"cadence":99}'.to_utf8_buffer())
	await create_timer(0.2).timeout
	check(s.power == 333 and s.cadence == 77, "GR7 power ignores external watts")
	out.put_packet('{"alive":true}'.to_utf8_buffer())
	out.put_packet('{"sensor":"gr7","erg_session":"one"}'.to_utf8_buffer())
	await create_timer(0.1).timeout
	s.set_erg(160)
	s._record({"sensor":"gr7","erg_session":"one","watts":160,"erg_status":"ERG"})
	check(s.erg_mode() == "ERG" and s.power == 333, "trainer target preserves measured watts")
	s._record({"sensor":"gr7","erg_session":"two"})
	check(s._erg_request.is_empty() and s.erg_mode() == "Manual target", "no ERG replay on reconnect")
	s.set_erg(0)
	var file := "user://test_gr7_%d.cfg" % OS.get_process_id()
	var cal = load("res://scripts/gr7_calibration.gd").new(file)
	for source in ["gr7", "sim", "second"]:
		s.assign("power", source)
		for i in 6:
			s._seen.power = s._now() + 1.1 * i
			s._seen.resistance = s._now()
			s._seen.cadence = s._now()
			s.power = 220 if i != 3 else 750
			cal.observe(s)
		check(cal.curves.has_section("test") == (source == "second"), "calibration eligibility for " + source)
	var stored := ConfigFile.new()
	check(stored.load(file) == OK and stored.get_value("test", "5_75") == [220.0], "stable calibration persists median watts per bike")
	DirAccess.remove_absolute(file)
	s.stop()
	s.devices = {"gr7": s.devices.gr7}
	s.assign("power", "gr7")
	s.remove_device("gr7")
	check(s.sources.power == "off" and s.sources.cadence == "off" and s.sources.resistance == "off", "removing a device clears its assignments")
	main.queue_free()
	await process_frame
	print("\n%s" % ("ALL PASSED" if failed == 0 else "%d FAILED" % failed))
	quit(1 if failed else 0)

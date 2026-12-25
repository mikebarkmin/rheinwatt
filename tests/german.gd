extends SceneTree
## The interface in German: no page may show a text that is still English.  godot --headless --path . -s tests/german.gd
var failed := 0
var english := RegEx.create_from_string("(?i)(?<![a-zäöüß])(the|your|you|with|and|of|to|for|ride|rides|now|next|then|week|today|load|on|route|power|heart|street|best|done|ahead|behind|level)(?![a-zäöüß])")
var seen := {}

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "" or DirAccess.dir_exists_absolute("user://rides"):
		print("Not started: this test needs an empty XDG_DATA_HOME of its own. Use tests/all.sh.")
		quit(1)
		return
	_run.call_deferred()

## Every text below a node, as it is shown.
func _texts(n: Node, out: Array) -> void:
	if n is OptionButton: for i in n.item_count: out.append_array([n.get_item_text(i), n.get_item_tooltip(i)])
	elif n is Label or n is Button or n is RichTextLabel: out.append(n.text)
	elif n is LineEdit: out.append(n.placeholder_text)
	elif n is AcceptDialog: out.append_array([n.title, n.dialog_text, n.ok_button_text])
	if n is SpinBox: out.append_array([n.prefix, n.suffix])
	if n is Control: out.append(n.tooltip_text)
	for c in n.get_children(true): _texts(c, out)

func _look(where: String, n: Node) -> void:
	var all := []
	_texts(n, all)
	for x in ["Mika, Liv und Sam", "Drum and Bass"]: all.erase(x)
	var wrong := {}
	for raw: String in all:
		var t := String(TranslationServer.translate(raw)) if raw != "" else ""
		for line in t.split("\n"):
			var bare := line.replace("Sweet Spot", "").replace("OpenStreetMap", "")
			if english.search(bare) and not "am " in bare.left(3): wrong[line] = true
		seen[t] = true
	_check(wrong.is_empty(), "%s is all German: %s" % [where, wrong.keys().slice(0, 6)])

func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.set_language("de")
	var ui: UI = main.ui
	_check(Lang.t("%.1f km", 4.5) == "4,5 km" and Lang.num(2.5, 1) == "2,5" and UI.gap(3.2) == "3,2 s", "German numbers have a comma")
	_check(Lang.route("Oberkassel lap 20 km") == "Oberkasseler Runde 20 km" and Lang.route("my own.gpx") == "my own.gpx", "routes are translated when they are shown")
	_look("the menu", ui)
	main.patient = true                       # the texts are enough, tests/tours.gd builds the land
	for id: String in Tours.all():
		main.load_route(Tours.PATH + id)
		for e: String in ["", "hard"]:
			main.set_effort(e)
			_look("the tour " + id, ui.route_info)
	main.patient = false
	main.world.finish_loading(0.0)
	main.loading = false
	ui.show_loading(false)
	_check(main.route.name.ends_with(" km") and not "Hügel" in main.route.name, "a route keeps its English name for the logbook")
	var today := Logbook.day_of(int(Time.get_unix_time_from_system()))
	for on in [false, true]:
		main.plan.on = false
		if on: ui.plan_page.plan = main.plan; main.plan.begin(today); main.plan.on = true
		for days in [0, 1, 3, 50]:
			for night in range(0, 7):
				var tip: Array = main.logbook.advice(today + days, night, main.plan)
				for t: String in tip.slice(1): _quiet(Lang.t(t))
		ui.plan_page.open(main.plan, main.logbook)
		_look("the plan", ui.plan_page)
		ui.plan_page.close()
	for id: String in Workout.LIST:
		var w := Workout.new(id, 200)
		while w.active():
			_quiet(w.title() + " " + w.note(150.0))
			w.index += 1
	ui.workout_page.open("sweetspot", 220)
	_look("the workout page", ui.workout_page)
	ui.workout_page.close()
	ui.explorer_page.open(main.explorer, Vector2.ZERO)
	_look("the explorer page", ui.explorer_page)
	ui.explorer_page.close()
	ui.sensor_menu.open()
	_look("the sensors", ui.sensor_menu)
	ui.sensor_menu.close()
	for slot: String in RiderKit.SLOTS:
		ui.wardrobe.show_slot(slot)
		_look("the outfit, " + slot, ui.wardrobe)
	main.load_route("res://routes/meadow_loop.gpx")
	main.set_effort("")
	UI.select(ui.workouts, "short")
	main.start_ride()
	main.sensors.sim_power = 190.0
	await process_frame
	var cues := {}
	var n := 0
	while n < 60 * 100:
		main._physics_process(1.0 / 60)
		if n % 60 == 0:
			main._process(0.0)
			cues[ui.cue.text] = true
			cues[ui.progress.text] = true
		n += 1
	main.finish()
	for c: String in cues: _quiet(Lang.t(c))
	_look("the ride", ui)
	_check(main.state == main.State.FINISH, "a ride in German comes to its end")
	ui.ride_page.open(main.logbook, ui.zones)
	_look("the ride page", ui.ride_page)
	ui.ride_page.close()
	ui.progress_button.pressed.emit()
	_look("the progress page", ui.progress_page)
	_check(quiet_wrong.is_empty(), "hints and advice are all German: %s" % [quiet_wrong.keys().slice(0, 6)])
	await _numbers(ui)
	main.set_language("en")
	_check(ui.route_info.text.contains("climbing") and Lang.t("%.1f km", 4.5) == "4.5 km", "and back to English")
	print("OK" if failed == 0 else "%d FAILED" % failed)
	quit(failed)

var quiet_wrong := {}
func _quiet(t: String) -> void:
	if english.search(t.replace("Sweet Spot", "")): quiet_wrong[t] = true


## Halves in the fields of own workouts, and a free part of one, which has no target.
func _numbers(ui: UI) -> void:
	ui.workout_page.open("", 200)
	ui.workout_page.add_row("steady", [7.5, 70, 0])
	var field: SpinBox = ui.workout_page.rows.get_child(-1).get_meta("fields")[0]
	var line := field.get_line_edit()
	for i in 3: await process_frame
	var shown := line.text
	line.grab_focus()
	for i in 2: await process_frame
	line.text = "8,5"
	line.text_changed.emit("8,5")
	ui.workout_page.title.grab_focus()
	for i in 3: await process_frame
	_check(shown == "7,5 min" and field.value == 8.5 and line.text == "8,5 min", "halves are shown and typed with a comma: %s, then %s" % [shown, line.text])
	ui.workout_page.close()
	var w := Workout.new("sweetspot", 200)
	w.steps = [["As you like", 60.0, 0.0, 0.0, "", {}], ["As you like", 60.0, 0.0, 0.0, "", {}]]
	_check(not "weniger" in w.note(180.0) and "180 W" in w.note(180.0) and not " 0 W" in w.note(180.0), "a free part asks for nothing: %s" % w.note(180.0))

extends SceneTree
## Logbook, FTP tests, explorer map and the connection to Polar (against a stand-in on this computer, never the real one).
## godot --headless --path . -s tests/progress.gd
const DAY := 86400
var failed := 0
var server := TCPServer.new()
var asked := []                 # the first lines that the stand-in got
var headers := []
var exercises := []
var answer := 200
var serving := true

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "" or DirAccess.dir_exists_absolute("user://rides"):
		print("Not started: this test needs an empty XDG_DATA_HOME of its own. Use tests/all.sh.")
		quit(1)
		return
	_run.call_deferred()

func _points(watts: Callable, seconds: int) -> Array:
	var out := []
	for i in seconds: out.append([i, i * 8.0, watts.call(i), 85, 140, 8.0, 0.0, 40.0, 51.23, 6.75])
	return out

func _serve() -> void:
	while serving:
		if server.is_connection_available():
			var c := server.take_connection()
			var text := ""
			while true:
				c.poll()
				if c.get_available_bytes() > 0: text += c.get_utf8_string(c.get_available_bytes())
				var head := text.get_slice("\r\n\r\n", 0)
				var long := 0
				for l in head.split("\r\n"):
					if l.to_lower().begins_with("content-length:"): long = l.get_slice(":", 1).to_int()
				if "\r\n\r\n" in text and text.length() >= head.length() + 4 + long: break
				if c.get_status() != StreamPeerTCP.STATUS_CONNECTED: break
				await process_frame
			asked.append(text.get_slice(" HTTP", 0))
			headers.append(text)
			var body := "[]"
			var code := answer
			if "/token" in asked[-1]: body = JSON.stringify({access_token = "made-up", token_type = "bearer", expires_in = 31535999, x_user_id = 4711})
			elif asked[-1].begins_with("DELETE"): code = 204
			elif asked[-1].ends_with("/users"): body = "{}"
			elif asked[-1].ends_with("/exercises"): body = JSON.stringify(exercises)
			elif asked[-1].ends_with("/nightly-recharge"): body = JSON.stringify({recharges = [{date = Time.get_date_string_from_system(), nightly_recharge_status = 1}, {date = "2020-01-01", nightly_recharge_status = 6}]})
			if code == 204: body = ""
			c.put_data(("HTTP/1.1 %d X\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [code, body.length(), body]).to_utf8_buffer())
			await create_timer(0.05).timeout
			c.disconnect_from_host()
		await process_frame

func _exercise(id: String, start: int, minutes: int, heart: int, sport: String) -> Dictionary:
	return {id = id, start_time = Time.get_datetime_string_from_unix_time(start + 7200), start_time_utc_offset = 120, duration = "PT%dM" % minutes, distance = 5000.0, heart_rate = {average = heart, maximum = heart + 20}, sport = "OTHER", detailed_sport_info = sport}

func _run() -> void:
	await _numbers()
	_tests_of_ftp()
	await _polar()
	await _game()
	serving = false
	print("%d failed" % failed)
	quit(1 if failed else 0)

func _numbers() -> void:
	var even := Logbook.digest(_points(func(_i: int) -> int: return 200, 3600), 1000, 200.0, true)
	_check(absf(even.load - 100.0) < 0.1 and absf(even.even - 200.0) < 0.1, "one hour at the FTP is a load of 100: %.1f" % even.load)
	var sprint := Logbook.digest(_points(func(i: int) -> int: return 600 if i >= 100 and i < 160 else 150, 1300), 1000, 200.0, true)
	_check(roundi(sprint.best[5]) == 600 and roundi(sprint.best[60]) == 600 and roundi(sprint.best[300]) == 240, "best power: %s" % sprint.best)
	_check(not Logbook.digest(_points(func(_i: int) -> int: return 200, 200), 1, 200.0, true).best.has(300), "no five minute best from three minutes")
	_check(Logbook.digest(_points(func(_i: int) -> int: return 200, 900), 1, 200.0, false).load == 0.0, "simulated power gives no load")
	var now := int(Time.get_unix_time_from_system())
	var today := Logbook.day_of(now)
	var b := Logbook.new()
	b.open("Tester")
	_check(b.advice(today)[0] == "easy", "a beginner starts gently")
	var ride := func(ago: int, watts: int, seconds: int, plan := "") -> void: b.add(Logbook.digest(_points(func(_i: int) -> int: return watts, seconds), now - ago * DAY, 200.0, true, plan))
	for ago in [30, 26, 22, 18, 14, 10, 6, 3]: ride.call(ago, 130, 3000)
	_check(b.advice(today)[0] == "ramp", "then a test: %s" % b.advice(today)[2])
	ride.call(12, 170, 1500, "ramp")
	_check(b.advice(today)[0] in ["sweetspot", "vo2", "threshold", "short"], "fresh legs get something hard: %s" % [b.advice(today)])
	_check(b.advice(today, 1)[0] == "easy", "but not after a bad night: %s" % b.advice(today, 1)[2])
	ride.call(1, 190, 2400)
	_check(b.advice(today)[0] in ["endurance", "easy"], "not hard two days running: %s" % [b.advice(today)])
	ride.call(0, 150, 3600)
	_check(b.advice(today)[0] == "", "and enough is enough: %s" % [b.advice(today)])
	var weeks := b.weeks(12, today)
	_check(weeks.size() == 12 and posmod(weeks[0].start + 3, 7) == 0 and weeks[-1].rides >= 1, "weeks begin on Monday")
	var c := Logbook.new()
	c.open("Tester")
	_check(c.rides.size() == b.rides.size() and c.record(5) == b.record(5), "the logbook is kept")
	c.open("Somebody else")
	_check(c.rides.is_empty(), "each rider has their own")
	DirAccess.make_dir_recursive_absolute("user://rides")
	var f := FileAccess.open("user://rides/2026-05-04T18-30-05.csv", FileAccess.WRITE)
	f.store_string("time_s,distance_m,power_w,cadence_rpm,heart_rate_bpm,speed_kmh,gradient_pct,elevation_m,lat,lon\n")
	for i in 900: f.store_string("%d,%.1f,%d,80,,28.0,0.00,34.0,%.6f,%.6f\n" % [i, i * 8.0, 150 + i * 7 % 40, 51.2315, 6.7468 + i * 0.00001])
	f.close()
	var e := Explorer.new()
	e.open("Somebody else")
	_check(Logbook.nameless().size() == 1 and c.take(Logbook.nameless(), 200.0, e) == 1 and Logbook.nameless().is_empty(), "an old ride is taken over once")
	_check(c.rides[0].real and c.rides[0].load > 5.0 and e.ridden.size() > 3, "with its power and its streets: %d pieces" % e.ridden.size())
	var e2 := Explorer.new()
	e2.open("Somebody else")
	_check(e2.ridden.size() == e.ridden.size() and e2.metres == e.metres, "which are kept too")
	for n: String in e.metres: _check(e.percent(n) > 0.0 and e.percent(n) <= 100.0, "%s %.1f %%" % [n, e.percent(n)])
	for id: String in Explorer.STAMPS: if not (Landmarks.SITES.has(id)): _check(false, "no landmark " + id)
	# over a bridge
	var g := Explorer.new()
	g.who = "x"
	var br: Dictionary = Landmarks.BRIDGES.oberkassel
	var from := Vector2(br.a[0], br.a[1])
	var to := Vector2(br.b[0], br.b[1])
	for i in int(from.distance_to(to) / 5.0): g.step(Streets.shared(), from.move_toward(to, i * 5.0))
	_check(g.stamps.has("oberkassel") and g.news.any(func(n: Array) -> bool: return n[0] == "stamp"), "a bridge counts half way over: %s" % [g.stamps.keys()])

func _tests_of_ftp() -> void:
	var w := Workout.new("ramp", 200)
	var limit := 262.0                      # what these legs can hold for a minute
	while w.active(): w.step(0.1, minf(w.target(), limit) if w.target() < limit * 1.1 else 90.0)
	_check(absf(w.result - 197) <= 8, "ramp: %d W from legs with a minute of %d W" % [w.result, limit])
	_check(w.elapsed < 1800.0, "after %.0f minutes" % (w.elapsed / 60.0))
	w = Workout.new("ramp", 200)
	for i in 600: w.step(0.1, 0.0)
	_check(w.index == 0, "the warm up does not end the ramp")
	w = Workout.new("twenty", 200)
	while w.active(): w.step(0.1, 220.0 if w.target() == 0 else float(w.target()))
	_check(w.result == 209, "twenty minutes at 220 W: %d W" % w.result)

func _polar() -> void:
	_check(Polar.seconds_of("PT1H30M20.5S") == 5420.5 and Polar.seconds_of("PT45M") == 2700.0 and Polar.seconds_of("nonsense") == 0.0, "durations")
	var now := int(Time.get_unix_time_from_system())
	var run := Polar.from_exercise(_exercise("a", now - 3600, 60, 160, "TRAIL_RUNNING"), 160.0)
	_check(run.when == now - 3600 and absf(run.load - 100.0) < 0.1 and run.sport == "Trail Running", "a run at the threshold: %s, load %.0f" % [run.sport, run.load])
	_check(Polar.from_exercise({}, 160.0).is_empty() and Polar.from_exercise({start_time = null, heart_rate = null, distance = null}, 160.0).is_empty(), "nonsense is left out")
	server.listen(8931, "127.0.0.1")
	_serve()
	var p := Polar.new()
	root.add_child(p)
	p.tokens = "http://127.0.0.1:8931/token"
	p.data = "http://127.0.0.1:8931/v3"
	var opened := []
	p.browse = func(url: String) -> void: opened.append(url)
	p.open("Tester")
	p.connect_to("", "")
	_check(opened.is_empty() and not p.connected(), "no key, no browser: " + p.status)
	p.connect_to("my-id", "my-secret")
	_check(opened.size() == 1 and "client_id=my-id" in opened[0] and not "my-secret" in opened[0], "the browser opens without the secret")
	var state: String = opened[0].get_slice("&state=", 1)
	await _visit("/polar?code=wrong&state=forged")
	_check(asked.is_empty() and not p.connected(), "a forged answer is ignored")
	await _visit("/polar?code=abc&state=" + state)
	for i in 300:
		if p.connected() and asked.size() >= 2: break
		await process_frame
	await create_timer(0.3).timeout
	_check(p.connected() and asked.size() == 2 and asked[0] == "POST /token" and asked[1] == "POST /v3/users", "connected: %s" % [asked])
	_check("grant_type=authorization_code&code=abc" in headers[0] and not "Tester" in headers[1], "and Polar does not learn the name")
	_check(FileAccess.get_unix_permissions(Polar.FILE) == (FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER), "the key can be read by its owner only")
	var b := Logbook.new()
	b.open("Tester")
	b.rides = []
	b.add(Logbook.digest(_points(func(_i: int) -> int: return 150, 2400), now - 5 * DAY, 200.0, true))
	exercises = [_exercise("a", now - DAY, 60, 165, "RUNNING"), _exercise("b", now - 5 * DAY - 60, 42, 140, "INDOOR_CYCLING"), _exercise("c", now - 3 * DAY, 90, 120, "ROAD_BIKING")]
	await p.sync(b, 160.0)
	_check(b.rides.size() == 3, "a run and a ride are new, the ride of the game is not counted twice: %d, %s" % [b.rides.size(), p.status])
	var today := Logbook.day_of(now)
	_check("running" in b.advice(today)[2], "the run counts: %s" % b.advice(today)[2])
	_check(p.last_night() == 1, "last night was " + Polar.NIGHTS[p.last_night()])
	var others := 0
	var cycled := 0
	for w: Dictionary in b.weeks(4, today):
		others += w.others
		cycled += w.rides
	_check(others == 1 and cycled == 2, "rides and other sports are told apart")
	await p.sync(b, 160.0)
	_check(b.rides.size() == 3 and "nothing new" in p.status, "again: " + p.status)
	answer = 500
	await p.sync(b, 160.0)
	_check(p.connected() and "500" in p.status, "a hiccup: " + p.status)
	answer = 401
	await p.sync(b, 160.0)
	_check(not p.connected() and b.rides.size() == 3, "permission gone: " + p.status)
	p.open("Somebody else")
	_check(p.client == "", "each rider has their own key")
	p.open("Tester")
	answer = 200
	await p.forget()
	_check(not "my-secret" in FileAccess.get_file_as_string(Polar.FILE), "forgotten means forgotten")
	p.queue_free()

func _visit(path: String) -> void:
	var c := StreamPeerTCP.new()
	c.connect_to_host("127.0.0.1", Polar.PORT)
	for i in 200:
		c.poll()
		if c.get_status() == StreamPeerTCP.STATUS_CONNECTED: break
		await process_frame
	c.put_data(("GET %s HTTP/1.1\r\nHost: localhost\r\n\r\n" % path).to_utf8_buffer())
	await create_timer(0.6).timeout
	c.disconnect_from_host()

func _game() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.load_roam("Luegallee")
	var before: int = main.logbook.rides.size()
	main.start_ride()
	main.sensors.sim_power = 200
	await process_frame
	for i in 60 * 90:
		main._physics_process(1.0 / 60)
		main.recorder.real = true
	_check(main.explorer.fresh > 100.0, "a ride through the city finds streets: %.0f m" % main.explorer.fresh)
	main.workout = Workout.new("ramp", 200)
	main.workout.result = 240
	main.ui.ftp.value = 200
	main._save_ride()
	_check(main.logbook.rides.size() == before + 1 and main.logbook.rides[-1].load > 0.0, "it is in the logbook: load %.1f" % main.logbook.rides[-1].load)
	main._accept_ftp()
	_check(main.ui.ftp.value == 240 and main.ui.zones.power == UI.zones_of(240), "the test sets FTP and zones: %s" % [main.ui.zones.power])
	main.to_menu()
	main.ui.zones.power = [101, 149, 203, 251]
	main.workout.result = 220
	main._accept_ftp()
	_check(main.ui.zones.power == [101, 149, 203, 251], "zones set by hand stay")
	main.ui.progress_button.pressed.emit()
	main.ui.explorer_button.pressed.emit()
	_check(main.ui.progress_page.visible and main.ui.explorer_page.visible and main.ui.explorer_page.list.get_child_count() == Explorer.totals().size(), "both pages open")
	var spot := Explorer.spot("rheinturm")
	var ll: Vector2 = main.ui.explorer_page._lat_lon(spot)
	_check(Streets.project(ll.x, ll.y).distance_to(spot) < 1.0, "a click on a landmark leads there")
	main.queue_free()
	await process_frame

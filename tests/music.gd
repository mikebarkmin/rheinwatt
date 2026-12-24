extends SceneTree
## The music that follows the ride.  godot --headless --path . -s tests/music.gd
var failed := 0

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void: _run.call_deferred()

## Plays without sound; gives back how many notes there were and what was wrong with them.
func _bars(m: Music, count: int, energy: int, cadence: float, soon := INF, then := 0) -> Dictionary:
	var out := {notes = 0, missing = {}, level_at = -1.0, loudest = 0}
	var t := 0.0
	var was := m.level
	while t < count * 240.0 / m.bpm:
		m._due = 0.0
		m._now = 0.0
		var dt := 15.0 / m.bpm
		m.follow(dt, energy, cadence, soon - t, then)
		var now := m.notes()
		for n: Array in now:
			if n[1] == "": continue
			out.notes += 1
			if not m.has_sound(n[1]): out.missing[n[1]] = true
			if n[3] < 0.55 or n[3] > 3.0 or n[2] > 6.0: out.missing["%s pitch %.2f, %.1f dB" % [n[1], n[3], n[2]]] = true
		out.loudest = maxi(out.loudest, now.size())
		if out.level_at < 0.0 and m.level != was: out.level_at = t
		m.next_step()
		t += dt
	return out

func _run() -> void:
	seed(5)
	_check("rock" in Music.genres() and "techno" in Music.genres(), "rock and techno are there")
	var m := Music.new()
	root.add_child(m)
	m.variety = false
	for id in Music.genres():
		m.genre = id
		var missing := {}
		var many := []
		for which: int in m.plan.songs.size():
			for level in 4:
				for cadence: float in [62.0, 90.0]:
					m._begin(which)
					m.bar = 0 if cadence < 80.0 or which == 0 else m.song.form.find("b") * 8 - 8
					m.level = level
					m.rpm = cadence
					m._steady = cadence
					m.bpm = m.beat_of(cadence)
					var r := _bars(m, 17 if which else 64, level, cadence)
					missing.merge(r.missing)
					if which == 0 and cadence > 80.0: many.append(r.notes)
			m.level = 0
			missing.merge(_bars(m, 3, 0, 90.0, 8.0, 3).missing)
		var wrong := []
		for s: Dictionary in m.plan.songs:
			for line: String in ["lead", "solo"]:
				for one: String in s[line].split("|"):
					var long := 0
					for n in one.strip_edges().split(" ", false): long += n.get_slice(":", 1).to_int()
					if long != 16: wrong.append("%s %s %s" % [s.name, line, one])
			for part: String in ["verse", "chorus", "bridge"]:
				for c: float in s[part]: if not c in s.scale: wrong.append("%s %s %d" % [s.name, part, c])
			if s.has("groove") and not m.plan.grooves.has(s.groove): wrong.append(s.groove)
		_check(wrong.is_empty(), "%s: all bars are full and all chords in the scale %s" % [id, wrong])
		_check(missing.is_empty(), "%s: every note of %d songs has its sound %s" % [id, m.plan.songs.size(), missing.keys()])
		_check(many[0] < many[1] and many[1] < many[2] and many[3] > many[2] * 0.95, "%s: more happens with more effort %s" % [id, many])
	# a long session: two hours at the same effort
	m.variety = true
	m.genre = ""
	m.genre = "rock"
	m.level = 3
	m._since = 0
	var names := []
	var longest := 0
	var same := 0
	for i in 2600:
		m.follow(2.7, 3, 88.0)
		for k in 16:
			m._due = 0.0
			m._now = 0.0
			m.notes()
			m.next_step()
		var now := "%s %d" % [m.song.name, m._shift]
		same = same + 1 if not names.is_empty() and names[-1] == now else 0
		longest = maxi(longest, same)
		if same == 0: names.append(now)
	var different := {}
	for n: String in names.slice(0, 12): different[n] = true
	_check(different.size() == 12 and longest <= 64, "two hours all out: %d songs, the first twelve all different, none longer than %d bars" % [names.size(), longest + 1])
	var again := {}
	for n: String in names: again[n] = true
	_check(again.size() >= 30, "%d of them in their own key" % again.size())
	var next := m.skip()
	_check(next != "" and m.song.name == next, "another song when the rider wants it: " + next)
	_check(absf(m.beat_of(90.0) - 90.0) < 0.1 and absf(m.beat_of(60.0) - 120.0) < 0.1, "a beat for each turn, or for each leg when that is slow")
	m.bpm = 88.0
	m.rpm = 88.0
	m._steady = 88.0
	for i in 200: m.follow(0.1, 1, 100.0)
	_check(absf(m.bpm - 100.0) < 2.5, "the tempo follows the legs: %.0f" % m.bpm)
	m._begin(0)
	m.level = 1
	m._since = 0
	var r := _bars(m, 6, 1, 90.0, 10.3, 3)
	_check(absf(r.level_at - 10.3) < 0.4 and m.level == 3, "the build-up ends with the interval, at %.2f instead of 10.3 s" % r.level_at)
	for i in 80: m.follow(0.1, 3, 0.0)
	_check(m._want == 0, "it calms down when nobody pedals")
	# the real thing: is it heard, and on time?
	m.genre = "techno"
	m._begin(0)
	m.loud = 1.0
	m.level = 1
	for other: String in ["left", "middle", "right"]: m._players[other].volume_db = -80.0      # the bass drum is the beat
	var listen := AudioEffectCapture.new()
	listen.buffer_length = 8.0
	AudioServer.add_bus_effect(0, listen)
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 6500:
		m.update(0.016, true, 1, 88.0)
		await create_timer(0.016).timeout
	var sound := listen.get_buffer(listen.get_frames_available())
	var rate := AudioServer.get_mix_rate()
	var low := 0.0
	var most := 0.0
	var kicks := []
	var top := 0.0
	for i in sound.size():                # the bass drum alone, below 90 Hz
		low += (sound[i].x - low) * 0.012
		top = maxf(top, absf(sound[i].x))
		most = maxf(most, absf(low))
	low = 0.0
	for i in sound.size():
		low += (sound[i].x - low) * 0.012
		if absf(low) > most * 0.5 and (kicks.is_empty() or i / rate - kicks[-1] > 0.45): kicks.append(i / rate)
	_check(top > 0.05 and top < 1.0, "it can be heard and is not too loud: %.2f" % top)
	var worst := 0.0
	for i in range(2, kicks.size()): worst = maxf(worst, absf(kicks[i] - kicks[i - 1] - 60.0 / 88.0))
	_check(kicks.size() >= 7 and worst < 0.02, "%d beats, none more than %.0f ms off" % [kicks.size(), worst * 1000.0])
	for i in 80:
		m.update(0.016, false, 0, 0.0)
	_check(not m.on, "and it ends")
	m.free()
	# in the game
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.set_music("rock")
	main.load_route("res://routes/cloud_pass.gpx")
	UI.select(main.ui.workouts, "vo2")
	main.start_ride()
	for i in 30:
		main._physics_process(1.0 / 60)
		main._make_music(1.0 / 60)
	_check(main.music.on and main.music.level == 0, "a workout begins calmly")
	main.workout.gone = 596.0
	main._make_music(1.0 / 60)
	_check(main.music.building, "before the first hard part it builds up")
	for i in 60 * 5:
		main._physics_process(1.0 / 60)
		main._make_music(1.0 / 60)
	_check(main.music._want == 3, "which is all out")
	main.toggle_pause()
	for i in 90: main._make_music(1.0 / 60)
	_check(not main.music.on, "a pause is quiet")
	main.set_music("")
	main.resume()
	main._make_music(1.0 / 60)
	_check(not main.music.on, "and so is no music")
	main.to_menu()
	main.free()
	quit(1 if failed else 0)

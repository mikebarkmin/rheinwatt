extends SceneTree
## The music that follows the ride.  godot --headless --path . -s tests/music.gd
var failed := 0

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1

func _init() -> void: _run.call_deferred()

## Plays some bars without sound; gives back when the level changed, and to which kind of part.
func _bars(m: Music, count: int, energy: int, cadence: float, soon := INF, then := 0) -> Dictionary:
	var out := {level_at = -1.0, kind = "", notes = 0}
	var t := 0.0
	var was := m.level
	while t < count * 240.0 / m.bpm:
		m._due = 0.0
		m._now = 0.0
		var dt := 15.0 / m.bpm
		m.follow(dt, energy, cadence, soon - t, then)
		out.notes += m.notes().size()
		if out.level_at < 0.0 and m.level != was:
			out.level_at = t
			out.kind = m.song.parts[m.part].kind
		m.next_step()
		t += dt
	return out

func _run() -> void:
	seed(5)
	_check("rock" in Music.genres() and "techno" in Music.genres(), "rock and techno are there")
	var m := Music.new()
	root.add_child(m)
	for id in Music.genres():
		m.genre = id
		var wrong := {}
		var short := []
		var many := [0, 0, 0, 0]
		for s: Dictionary in m.plan.songs:
			if s.parts.size() != 8 or s.build.size() != 2 or s.fall.size() != 4: short.append(s.name)
			for p: Dictionary in s.parts:
				for level in 5:
					var bars: Array = p.levels[level]
					if bars.size() != Music.PART: short.append(s.name)
					for b: float in bars:
						var out := []
						for one: Array in m._bar(int(b)): for n: PackedInt32Array in one: m._note(out, n, 0.0007)
						if out.is_empty(): short.append("%s %s %d is silent" % [s.name, p.kind, level])
						for n: Array in out:
							if not m.has_sound(n[1]) or not m._players.has(n[0]): wrong[n[1]] = true
							elif n[7] >= 0.0 and (n[3] < 0.7 or n[3] > 1.6) or n[2] > 6.0 or n[2] < -60.0: wrong["%s %.2f %.0f dB" % [n[1], n[3], n[2]]] = true
							if level < 4: many[level] += 1
		_check(short.is_empty(), "%s: %d songs of eight parts, no bar is empty %s" % [id, m.plan.songs.size(), short.slice(0, 5)])
		_check(wrong.is_empty(), "%s: every note has its sound, close to its own height %s" % [id, wrong.keys().slice(0, 8)])
		_check(many[0] < many[1] and many[1] < many[2] and many[2] < many[3], "%s: more happens with more effort" % id)
	# a long session: two hours at the same effort
	m.genre = "rock"
	m.level = 3
	m._since = 0
	var names := []
	var longest := 0
	var same := 0
	for i in 2600:
		m.follow(2.7, 3, 88.0)
		for k in 16: m.next_step()
		var now := "%s %d" % [m.song.name, m._shift]
		same = same + 1 if not names.is_empty() and names[-1] == now else 0
		longest = maxi(longest, same)
		if same == 0: names.append(now)
	var different := {}
	for n: String in names.slice(0, 12): different[n] = true
	_check(different.size() == 12 and longest <= 64, "two hours: %d songs, the first twelve all different, none longer than %d bars" % [names.size(), longest + 1])
	var again := {}
	for n: String in names: again[n] = true
	_check(again.size() >= 30, "%d of them in their own key" % again.size())
	var next := m.skip()
	_check(next != "" and m.song.name == next, "another song when the rider wants it: " + next)
	m.level = 0
	_check(absf(m.beat_of(60.0) - 60.0) < 0.1, "slow and easy legs have slow music")
	m.level = 2
	_check(absf(m.beat_of(90.0) - 90.0) < 0.1 and absf(m.beat_of(60.0) - 120.0) < 0.1, "a beat for each turn, or for each leg when that is slow")
	m.bpm = 88.0
	m.rpm = 88.0
	m._steady = 88.0
	for i in 200: m.follow(0.1, 1, 100.0)
	_check(absf(m.bpm - 100.0) < 2.5, "the tempo follows the legs: %.0f" % m.bpm)
	for soon: float in [10.3, 13.9]:
		m._begin(0)
		m.level = 1
		m._since = 0
		var r := _bars(m, 6, 1, 90.0, soon, 3)
		_check(absf(r.level_at - soon) < 0.4 and m.level == 3 and r.kind == "C", "the build-up ends with the interval, at %.2f instead of %.1f s, and a chorus begins" % [r.level_at, soon])
	m._begin(0)
	m.level = 0
	m._since = 0
	m.next_cadence = 112.0
	m.follow(0.0, 0, 60.0)
	m._tempo(60.0)
	_bars(m, 3, 0, 60.0, 10.0, 3)
	_check(m.level == 3 and absf(m.bpm - 112.0) < 1.0, "a sprint begins with its own tempo: %.0f" % m.bpm)
	m.next_cadence = 60.0
	m.follow(0.1, 3, 112.0, 30.0, 0)
	m.hit()
	_check(absf(m.bpm - 112.0) < 1.0, "and keeps it")
	m.next_cadence = 0.0
	m.follow(0.1, 0, 60.0, INF, 0)
	m.hit()
	while m.step % 4 != 0: m.next_step()
	var tempo := []
	for i in 80:
		m._due = 0.0
		m._now = 0.0
		m.notes()
		m.next_step()
		m.follow(15.0 / m.bpm, 0, 60.0)
		tempo.append(m.bpm)
		if i == 63: _check(m._fall < 0 and m.bar == 0 and m.step == 0 and m.song.parts[m.part].kind == "V", "after four bars the calm part begins")
	var worst_jump := 0.0
	for i in range(1, tempo.size()): worst_jump = maxf(worst_jump, tempo[i - 1] / tempo[i])
	_check(tempo[8] > 100.0 and absf(tempo[-1] - 60.0) < 2.5 and worst_jump < 1.05, "after a sprint it slows down gently: %.0f, %.0f, %.0f, %.0f" % [tempo[0], tempo[16], tempo[32], tempo[-1]])
	for i in 80: m.follow(0.1, 3, 0.0)
	_check(m._want == 0, "it calms down when nobody pedals")
	# the real thing: is it heard, and on time?
	m.genre = "techno"
	m._begin(0)
	m.loud = 1.0
	m.level = 1
	for other: String in ["bass", "drums", "left", "right", "tones", "lead"]: m._players[other].volume_db = -80.0      # the bass drum is the beat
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
	for what: String in ["power", "cadence"]: main.sensors.sources[what] = "sim"      # whatever this computer has chosen
	main.start_ride()
	for i in 30:
		main._physics_process(1.0 / 60)
		main._make_music(1.0 / 60)
	_check(main.music.on and main.music.level == 0, "a workout begins calmly")
	main.workout.gone = 596.0
	main._make_music(1.0 / 60)
	_check(main.music.building, "before the first hard part it builds up")
	var ride := func(seconds: float, watts: float) -> void:
		for i in int(seconds * 60):
			main._physics_process(1.0 / 60)
			main.sensors.power = watts * main.ui.ftp.value
			main.sensors.cadence = 90.0
			main._make_music(1.0 / 60)
	ride.call(5.0, 0.3)
	_check(main.music._want == 3, "which is all out, even if the rider is not: the workout leads")
	var easy: Array = main.workout.steps[2]
	main.workout.index = 2
	main.workout.gone = 0.0
	ride.call(5.0, 1.3)
	_check(main.music._want == Music.level_for(easy[2]) and absf(main.music.bpm - main.music.beat_of(clampf(remap(easy[2], 0.5, 1.0, 84.0, 92.0), 82.0, 95.0))) < 2.5, "the recovery is calm, at %.0f beats" % main.music.bpm)
	main.workout.index = main.workout.steps.size()
	ride.call(12.0, 1.1)
	_check(main.music._want == 3, "without a workout the watts of the rider decide")
	var bright: float = main.music._drive
	ride.call(4.0, 0.92)
	_check(main.music._want == 3, "it does not flutter at the border")
	ride.call(20.0, 0.45)
	_check(main.music._want == 0 and main.music._drive < bright - 0.5, "less watts, calm music: %d" % main.music._want)
	ride.call(12.0, 0.85)
	_check(main.music._want >= 2, "more watts, and it gets livelier: %d" % main.music._want)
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

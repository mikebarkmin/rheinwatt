extends SceneTree
## The host of the radio: says something now and then, never over the coach and never in a hard part.
## Run:  godot --headless --path . -s tests/host.gd

const DT := 0.1
const SAYS := 4.0                    # seconds that a remark takes here
var failed := 0
var songs := {}


func _init() -> void:
	_run()
	print("ALL HOST CHECKS PASSED" if failed == 0 else "SOMETHING FAILED")
	quit(mini(failed, 1))


func _check(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: failed += 1


## A ride of so many seconds with a song of three minutes after the other: [[second, what was said, watts as a share of the FTP]]
func _ride(language: String, workout: String, seconds: float, coach := Callable(), sky := {}, station := "rock") -> Array:
	var h := Host.new()
	root.add_child(h)
	h.language = language
	var music := Music.new()
	music.on = true
	var w := Workout.new(workout, 200)
	var out := []
	var clock := 0.0
	var until := 0.0
	var talks := false
	while clock < seconds:
		clock += DT
		if w.active(): w.step(DT, w.target(), 90.0)
		music.number = int(clock / 180.0) % 16
		music.song = songs[station][music.number]
		talks = coach.is_valid() and coach.call(clock)
		var before := h.said.size()
		h.step(DT, station, music, w, talks, false, clock, sky)
		if h.said.size() > before:
			out.append([clock, h.said[-1], w.steps[w.index][2] if w.active() else 0.0, talks])
			until = clock + SAYS
		elif clock > until: h.quiet()
	h.free()
	music.free()
	return out


func _run() -> void:
	for id: String in Music.genres():
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://music/%s.json" % id))
		songs[id] = j.songs.map(func(s: Array) -> Dictionary: return {name = s[0], artist = s[1]})
	for language: String in ["de", "en"]:
		var h := Host.new()
		root.add_child(h)
		h.language = language
		var lost := []
		for k: String in ["hello", "hard soon", "after", "half", "hour", "nearly", "rain", "snow", "christmas"] + songs.keys(): if not h.has_piece(k): lost.append(k)
		_check(lost.is_empty(), "%s: every remark is recorded %s" % [language, lost])
		if language == "de":
			lost = []
			var many := 0
			for id: String in songs:
				for i in songs[id].size():
					many += 1
					for k: String in ["%s_%d" % [id, i], songs[id][i].artist]: if not h.has_piece(k): lost.append(k)
			_check(lost.is_empty() and h.has_piece("now") and h.has_piece("next"), "%d songs with a spoken title and artist %s" % [many, lost])
		h.free()
	var free := _ride("de", "", 2400.0)
	for r: Array in free: print("      %4d s  %s" % [r[0], r[1]])
	_check(free.size() >= 6 and free.size() <= 16, "%d remarks in 40 minutes" % free.size())
	var close := 0
	for i in range(1, free.size()): if free[i][0] - free[i - 1][0] < 30.0: close += 1
	_check(close == 0, "not one after the other")
	var hard := _ride("de", "vo2", 2400.0)
	for r: Array in hard: print("      %4d s  %3d %%  %s" % [r[0], r[2] * 100, r[1]])
	_check(not hard.is_empty() and hard.all(func(r: Array) -> bool: return r[2] < 0.86), "nothing in a hard part of a workout (%d remarks)" % hard.size())
	var coach := func(t: float) -> bool: return fmod(t, 20.0) < 8.0
	_check(_ride("de", "", 1200.0, coach).all(func(r: Array) -> bool: return not r[3]), "never over the coach")
	var english := _ride("en", "", 1200.0, Callable(), {falls = 1})
	_check(english.size() >= 2 and english.size() <= 4, "in English without names of songs: %s" % [english.map(func(r: Array) -> String: return r[1])])
	_check(_ride("de", "", 900.0, Callable(), {}, "aux").is_empty() if songs.has("aux") else true, "nothing while another player is on")

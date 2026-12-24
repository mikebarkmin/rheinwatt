class_name Music extends Node
## Music that is played live, note by note, and follows the ride: the beat keeps to the cadence, the arrangement to the effort.
## A genre is data: music/rock.json has its patterns and songs, music/rock.kit its instruments (tools/make_music.py).
##
## A track of a level is one of
##   {drum, p}        p has 16 or 32 steps, 1 to 9 is how hard, anything else is a rest
##   {play, p, low}   a tone of the chord, "low" is the lowest MIDI note; O its root, x damped, o an octave up, 5 the fifth, . stops,
##                    - goes on; with "as": "chord" the digits walk up the chord. "$riff" takes the pattern of the song, in the chorus "riff2"
##   {lead}           the tune of the song, on its "voice"; "late" makes an echo of it
##   {once, long}     a sound that lasts as long as the build-up
## and has v (dB), on (left, middle, right), in (verse, chorus), below / above (only when the beat is slower / faster than this),
## maybe (left out in some parts of the song).
##
## A song has a form, for example vvcvcbcc: verse, chorus and bridge, eight bars each. Each has its chords (halftones above the key), the
## chorus its tune "lead" and the bridge "solo", as "degree of the scale:steps long" with r for a rest and | between bars. "groove" takes other
## drums, "more" are tracks of its own for the levels from ... to. Songs come in any order; when all have been played they come again
## in other keys and with other drums.
##
## Four levels: 0 calm, 1 rolling, 2 pushing, 3 all out. Before a hard interval the last two bars build up to it.
## A bar has 16 steps. Notes are given to the audio engine a little before they are due, each with just enough silence in front,
## so that they sound exactly on time whatever the pictures do.

const FOLDER := "res://music"
const AHEAD := 0.16                 # seconds that are planned in advance: longer than a slow frame
const PAD := 0.25                   # silence in front of every sound
const VOICES := 48
const HOLD := 8                     # bars that a level lasts at least when nobody has planned the ride
const SHIFTS := [2, -2, 3, -3, 5]   # halftones, for a song that comes again

var genre := "":
	set(v):
		if v != "" and not v in genres(): v = ""
		if v == genre: return
		genre = v
		_silence()
		_open()
var loud := 0.6                     # 0 ... 1
var level := 0                      # what is played now
var rpm := 88.0                     # the cadence the beat follows
var bpm := 88.0                     # beats a minute now
var building := false
var on := false                     # whether it sounds
var plan := {}                      # the genre: levels, build, fills, songs
var song := {}
var bar := 0                        # of the song
var step := 0                       # of the bar
var played := 0                     # notes, for the tests
var variety := true                 # leaves tracks out here and there

var _kit := {}                      # sound -> AudioStreamWAV
var _notes := {}                    # "power" -> its notes, lowest first
var _players := {}                  # "left", "right", "middle", "drums" -> AudioStreamPlayer
var _clock := AudioStreamPlayer.new()
var _was := 0.0
var _now := 0.0                     # seconds of sound so far, exactly in step with the notes
var _due := 0.0                     # when the next step sounds
var _want := 0                      # the level that is asked for
var _soon := 0                      # and the one after the next change
var _left := INF                    # seconds until then
var _rose := false
var _queue := []                    # songs still to come
var _heard := {}                    # song -> how often
var _shift := 0
var _groove := ""
var _tunes := {}                    # "lead" and "solo" of the song: for each bar [step, degree, steps long]
var _without := []                  # tracks that rest in this part
var _skip := false
var _since := 0                     # bars on this level
var _hit := false                   # a new part begins with the next beat
var _fill := 0
var _held := {}                     # track -> [voice, player, when it ends or INF]
var _ends := []                     # [voice, player, when]
var _fade := 0.0
var _duck := 1.0
var _still := 0.0                   # seconds without pedalling
var _steady := 88.0


static func genres() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(FOLDER): if f.get_extension() == "kit": out.append(f.get_basename())
	return out


static func name_of(id: String) -> String:
	return id.capitalize()


## The level for a share of the FTP.
static func level_for(share: float) -> int:
	return 3 if share >= 0.95 else 2 if share >= 0.78 else 1 if share >= 0.58 else 0


func _ready() -> void:
	var room := AudioEffectReverb.new()
	room.room_size = 0.45
	room.damping = 0.6
	room.wet = 0.10
	room.dry = 0.95
	room.hipass = 0.25
	var glue := AudioEffectCompressor.new()
	glue.threshold = -10.0
	glue.ratio = 2.0
	glue.attack_us = 8000.0
	glue.release_ms = 160.0
	glue.gain = 2.0
	var top := AudioEffectHardLimiter.new()
	top.ceiling_db = -1.0
	_bus("Music", "Master", [room, glue, top])
	var filter := AudioEffectLowPassFilter.new()
	filter.cutoff_hz = 18000.0
	_bus("MusicTones", "Music", [filter])
	for side: Array in [["MusicLeft", -0.75], ["MusicRight", 0.75]]:
		var pan := AudioEffectPanner.new()
		pan.pan = side[1]
		_bus(side[0], "MusicTones", [pan])
	for p: Array in [["drums", "Music"], ["middle", "MusicTones"], ["left", "MusicLeft"], ["right", "MusicRight"]]:
		var player := AudioStreamPlayer.new()
		var many := AudioStreamPolyphonic.new()
		many.polyphony = VOICES
		player.stream = many
		player.bus = p[1]
		add_child(player)
		_players[p[0]] = player
	var quiet := AudioStreamWAV.new()       # its position tells how far the engine has mixed
	quiet.format = AudioStreamWAV.FORMAT_8_BITS
	quiet.mix_rate = roundi(AudioServer.get_mix_rate())
	var data := PackedByteArray()
	data.resize(quiet.mix_rate * 10)
	quiet.data = data
	quiet.loop_mode = AudioStreamWAV.LOOP_FORWARD
	quiet.loop_end = data.size()
	_clock.stream = quiet
	_clock.bus = "Music"
	add_child(_clock)


func _bus(bus: String, to: String, effects: Array) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, to)
	while AudioServer.get_bus_effect_count(i) > 0: AudioServer.remove_bus_effect(i, 0)
	for e: AudioEffect in effects: AudioServer.add_bus_effect(i, e)


func _open() -> void:
	_kit.clear()
	_notes.clear()
	plan = {}
	if genre == "": return
	plan = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [FOLDER, genre]))
	var f := FileAccess.open("%s/%s.kit" % [FOLDER, genre], FileAccess.READ)
	var index: Dictionary = JSON.parse_string(f.get_line())
	var from := f.get_position()
	for what: String in index:
		var e: Array = index[what]             # rate, first byte, bytes
		var s := AudioStreamWAV.new()
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.mix_rate = int(e[0])
		var data := PackedByteArray()
		data.resize(int(PAD * e[0]) * 2)
		f.seek(from + int(e[1]))
		data.append_array(f.get_buffer(int(e[2])))
		s.data = data
		_kit[what] = s
		var note := what.get_slice("_", 1).to_int()
		if note > 0:
			var family := what.get_slice("_", 0)
			if not _notes.has(family): _notes[family] = []
			if not note in _notes[family]: _notes[family].append(note)
	for family: String in _notes: _notes[family].sort()
	_queue.clear()
	_heard.clear()
	_next_song()


func _begin(which: int) -> void:
	song = plan.songs[posmod(which, plan.songs.size())]
	_shift = 0
	_groove = song.get("groove", "")
	_tunes = {lead = tune(song.lead), solo = tune(song.solo)}
	_without.clear()
	bar = 0
	step = 0


## The one that comes after this.
func coming() -> int:
	if _queue.is_empty():
		_queue = range(plan.songs.size())
		_queue.shuffle()
		if _queue.size() > 1 and plan.songs[_queue[0]] == song: _queue.append(_queue.pop_front())      # not twice in a row
	return _queue[0]


func _next_song() -> void:
	var which := coming()
	_queue.pop_front()
	_begin(which)
	var before: int = _heard.get(which, 0)
	_heard[which] = before + 1
	if before == 0: return
	_shift = SHIFTS[(which + before) % SHIFTS.size()]
	_groove = (plan.grooves.keys() + [""]).pick_random()


## The rider wants another song: it begins with the next beat. Gives back its name.
func skip() -> String:
	if plan.is_empty(): return ""
	var which := coming()
	if on: _skip = true
	else: _next_song()
	return plan.songs[which].name


## "4:6 5:2 r:8 | ..." as [step, degree, steps long] for each bar.
static func tune(text: String) -> Array:
	var out := []
	for part in text.split("|"):
		var line := []
		var at := 0
		for n in part.strip_edges().split(" ", false):
			var long := n.get_slice(":", 1).to_int()
			if not n.begins_with("r"): line.append([at, n.get_slice(":", 0).to_int(), long])
			at += long
		out.append(line)
	return out


## Every frame. energy 0 ... 3, cadence of the rider or of the workout, soon: seconds until the plan changes to the level `then`.
func update(dt: float, playing: bool, energy: int, cadence: float, soon := INF, then := 0, speaking := false) -> void:
	var wanted := playing and genre != "" and loud > 0.01
	if wanted and not on: _start(energy, cadence)
	_fade = move_toward(_fade, 1.0 if wanted else 0.0, dt * (4.0 if wanted else 1.6))
	if on and _fade <= 0.0: _silence()
	if not on: return
	_duck = lerpf(_duck, 0.32 if speaking else 1.0, 1.0 - exp(-dt * (9.0 if speaking else 2.5)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(loud * loud * _fade * _duck, 0.0001)))
	follow(dt, energy, cadence, soon, then)
	_open_up(dt)
	_time()
	while _due < _now + AHEAD:
		if _due < _now - 0.3: _due = _now + 0.02         # the game stood still: go on from here
		for n: Array in notes(): _strike(n)
		_due += next_step()
	_end_notes()


## What the ride asks for.
func follow(dt: float, energy: int, cadence: float, soon := INF, then := 0) -> void:
	_still = _still + dt if cadence < 30.0 else 0.0
	_want = clampi(energy, 0, 3) if _still < 5.0 else 0
	if cadence >= 30.0:
		_steady = lerpf(_steady, cadence, 1.0 - exp(-dt / 4.0))
		if absf(_steady - rpm) > 2.0: rpm = _steady        # small changes would only make the beat nervous
	var goal := beat_of(rpm)
	bpm = goal if absf(goal - bpm) > 30.0 else move_toward(bpm, goal, dt * 3.0)
	_soon = then
	_left = soon
	var was := building
	building = then >= 2 and then > level and soon < 2.0 * 240.0 / bpm
	if building and not was: _rose = false


## Beats a minute for a cadence: one for each turn of the pedals, or one for each leg when that would be too slow.
func beat_of(cadence: float) -> float:
	var twice: bool = cadence < float(plan.get("legs_below", 72.0)) + (2.0 if bpm > 105.0 else -2.0)
	return clampf(cadence * (2.0 if twice else 1.0), 60.0, 190.0)


## The plan has changed: the new part begins with the next beat, wherever the bar is.
func hit() -> void:
	_hit = _want != level or _since > 0        # unless the build-up has just brought it


func _start(energy: int, cadence: float) -> void:
	for p: String in _players: _players[p].play()
	_clock.play()
	on = true
	_was = 0.0
	_now = 0.0
	_due = 0.12
	_steady = cadence if cadence >= 30.0 else rpm
	rpm = _steady
	bpm = beat_of(rpm)
	level = clampi(energy, 0, 3)
	_since = 0
	step = 0
	bar = bar / 8 * 8


func _silence() -> void:
	for p: String in _players: _players[p].stop()
	_clock.stop()
	on = false
	_held.clear()
	_ends.clear()


func _time() -> void:
	var at := _clock.get_playback_position()
	_now += at - _was if at >= _was else at - _was + 10.0
	_was = at


## Electronic music opens its filter with the effort, and all the way during a build-up.
func _open_up(dt: float) -> void:
	var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("MusicTones"), 0)
	var open: Array = plan.get("filter", [18000, 18000, 18000, 18000])
	var to: float = 9000.0 if building and plan.has("filter") else open[level]
	filter.cutoff_hz = filter.cutoff_hz * pow(to / filter.cutoff_hz, 1.0 - exp(-dt * (0.5 if building else 3.0)))


## Seconds to the next step; and moves on to it.
func next_step() -> float:
	step += 1
	if step >= 16:
		step = 0
		bar += 1
		_since += 1
	return 15.0 / bpm


## The notes of this step: [player, sound, volume in dB, pitch, seconds late, track that it replaces or ""].
func notes() -> Array:
	var out := []
	var left := _left - (_due - _now)               # until the plan changes, from this step on
	var drop := building and left < 30.0 / bpm      # the change is nearest to this beat
	if (_hit or drop or _skip) and step % 4 == 0:
		var other := _skip
		_skip = false
		_hit = false
		level = _soon if drop else _want
		building = false
		_since = 0
		step = 0
		bar = (bar / 8 + 1) * 8              # a new part of the song
		if other or bar >= song.form.length() * 8: _next_song()
		_choose()
		out.append(["drums", "crash", -5.0 if level > 1 else -14.0, 1.0, 0.0, ""])
	elif step == 0:
		if _want != level and not building and (_since >= HOLD or _want == 0 and _since >= 2):
			if _want > level: out.append(["drums", "crash", -6.0, 1.0, 0.0, ""])
			level = _want
			_since = 0
		if bar >= song.form.length() * 8: _next_song()
		if bar % 8 == 0: _choose()
		_fill = randi() % plan.fills.size()
		if level == 3 and bar % 8 == 0 and out.is_empty(): out.append(["drums", "crash", -7.0, 1.0, 0.0, ""])
	var part := part_now()
	var chords: Array = song[part]
	var root := int(chords[bar % chords.size()])
	var tracks: Array = plan.build[0 if left > 240.0 / bpm else 1] if building else _tracks()
	var filling: bool = not building and level > 0 and bar % 8 == 7 and step >= 8
	for t: Dictionary in tracks:
		var where: String = t.get("in", "")
		if where != "" and (where == "chorus") != (part == "chorus"): continue
		if not building and t in _without: continue
		if bpm >= float(t.get("below", INF)) or bpm < float(t.get("above", 0.0)): continue
		if filling and t.has("drum"): continue
		_track(out, t, root, part)
	if filling:
		for what: String in plan.fills[_fill]: _drum(out, {drum = what, p = plan.fills[_fill][what], v = -4.0}, step - 8)
	return out


## "verse", "chorus" or "bridge". All out there are fewer verses.
func part_now() -> String:
	var letter: String = song.form[bar / 8 % song.form.length()]
	if letter == "v" and level == 3 and bar / 8 % 4 != 0: return "chorus"
	return {"v": "verse", "c": "chorus", "b": "bridge"}[letter]


## The tracks of this level, with the drums of the groove and what only this song has.
func _tracks() -> Array:
	var all: Array = plan.levels[level]
	var drums: Array = plan.grooves.get(_groove, {}).get(str(level), [])
	if not drums.is_empty(): all = all.filter(func(t: Dictionary) -> bool: return not t.has("drum")) + drums
	for t: Dictionary in song.get("more", []): if level >= int(t.from) and level <= int(t.to): all = all + [t]
	return all


func _choose() -> void:
	_without = _tracks().filter(func(t: Dictionary) -> bool: return t.has("maybe") and randf() < 0.3) if variety else []


func _drum(out: Array, t: Dictionary, i: int) -> void:
	var pattern: String = t.p
	var hard := pattern.unicode_at(i % pattern.length()) - 48
	if hard < 1 or hard > 9: return
	var what: String = t.drum
	if not _kit.has(what): what += str(1 + randi() % 2)              # snare1 and snare2
	out.append(["drums", what, t.get("v", 0.0) + linear_to_db(hard / 9.0) + randf_range(-0.8, 0.4), randf_range(0.985, 1.015), randf() * 0.004, ""])


func _track(out: Array, t: Dictionary, root: int, part: String) -> void:
	if t.has("once"):                          # a rising noise that ends with the change
		if not _rose: out.append(["drums", t.once, t.v, clampf(t.long / maxf(_left, 0.1), 0.6, 3.0), 0.0, "once"])
		_rose = true
		return
	if t.has("drum"):
		_drum(out, t, step + (bar % 2) * 16)
		return
	var on_player: String = t.get("on", "middle")
	var v: float = t.get("v", 0.0) + randf_range(-0.7, 0.3)
	if t.has("lead"):
		if part == "verse": return
		var line: Array = _tunes.solo if part == "bridge" else _tunes.lead
		line = line[bar % line.size()]
		var voice: String = song.get("voice", t.lead)
		v += plan.voices.get(voice, 0.0)
		for n: Array in line:                 # [step, degree of the scale, steps long]
			var late: int = t.get("late", 0)            # an echo comes some steps later
			if int(n[0]) + late == step:
				_note(out, voice, int(song.tune) + _shift + _degree(n[1]), v, on_player, t.lead + str(late), 0.0, "")
				out.append([on_player, "", 0.0, 1.0, float(n[2]) * 15.0 / bpm, t.lead + str(late)])
		return
	var pattern: String = t.p
	if pattern.begins_with("$"): pattern = song[pattern.substr(1) + ("2" if part == "chorus" and song.has(pattern.substr(1) + "2") else "")]
	var i := (step + (bar % 2) * 16) % pattern.length()
	var c := pattern[i]
	if c == "-": return
	var track: String = "%s %s" % [t.play, on_player]
	if c == ".":
		if not t.get("rings", false): out.append([on_player, "", 0.0, 1.0, 0.0, track])
		return
	var low := int(t.get("low", 40))
	var key := posmod(int(song.key) + _shift + root - low, 12) + low
	match t.get("as", "root"):
		"root":                                 # O open, x damped, o an octave higher, 5 the fifth
			_note(out, t.damped if c == "x" and t.has("damped") else t.play, key + (12 if c == "o" else 7 if c == "5" else 0), v - (2.0 if c == "x" else 0.0), on_player, track, randf() * 0.006, t.get("take", ""))
		"chord":                                # the digits walk up the chord
			var at := _scale().find(root)
			var k := c.unicode_at(0) - 48
			var up: int = _degree(at + [0, 2, 4][k % 3]) - root + 12 * (k / 3)
			_note(out, t.play, key + up, v, on_player, "" if t.get("rings", false) else track, randf() * 0.004, "")


func _scale() -> Array:
	var out := []
	for s: Variant in song.scale: out.append(int(s))
	return out


## Halftones above the key note for a degree of the scale; 7 is the octave.
func _degree(d: int) -> int:
	var scale := _scale()
	return scale[posmod(d, 7)] + 12 * floori(d / 7.0)


## Plays the nearest recorded note a little faster or slower.
func _note(out: Array, family: String, note: int, v: float, player: String, track: String, late: float, take: String) -> void:
	var best := 0
	for n: int in _notes[family]: if best == 0 or absi(n - note) < absi(best - note): best = n
	out.append([player, "%s_%d%s" % [family, best, take], v, pow(2.0, (note - best) / 12.0), late, track])


func has_sound(what: String) -> bool:
	return _kit.has(what)


func _strike(n: Array) -> void:
	var player: AudioStreamPlayer = _players[n[0]]
	var many: AudioStreamPlaybackPolyphonic = player.get_stream_playback()
	if n[5] != "" and _held.has(n[5]):
		_ends.append([_held[n[5]][0], _held[n[5]][1], _due + n[4]])       # a string has one tone at a time
		_held.erase(n[5])
	if n[1] == "": return
	AudioServer.lock()                     # nothing may be mixed between looking at the clock and starting the note
	_time()
	var wait: float = _due + n[4] - _now
	var id := many.play_stream(_kit[n[1]], maxf(PAD - wait * n[3], 0.0), n[2], n[3])
	AudioServer.unlock()
	if id == AudioStreamPlaybackPolyphonic.INVALID_ID: return
	played += 1
	if n[5] != "": _held[n[5]] = [id, many]


func _end_notes() -> void:
	for e: Array in _ends.duplicate():
		if e[2] > _now + 0.01: continue
		if e.size() == 3:
			e[1].set_stream_volume(e[0], -80.0)            # fades within one piece of the mix, without a click
			e.append(true)
			e[2] = _now + 0.08
		else:
			e[1].stop_stream(e[0])
			_ends.erase(e)

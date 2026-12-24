class_name Music extends Node
## Music that is played live, note by note, and follows the ride: the beat keeps to the cadence, the arrangement to the watts.
## Which instruments play and what they do depends on the level, see level_for; within a level every watt more makes it louder, brighter
## and gives the drums and guitars more weight, see _colour.
## A genre has a file music/rock.notes, its songs, written by tools/compose.py; it names the files music/*.kit that hold its instruments,
## made by tools/make_music.py. When two have the same, the first one counts.
##
## After something hard the music does not just stop: four bars of their own ring out, slow down and lead into the calm part.
## A song has parts of eight bars: verse (V), chorus (C), bridge (B), solo (S). Each is there for five efforts: 0 calm, 1 rolling, 2 pushing,
## 3 all out, and all out for slow legs. A hard interval begins with a chorus, after two bars that build up to it.
## A bar has 16 steps. Notes are given to the audio engine a little before they are due, each with just enough silence in front,
## so that they sound exactly on time whatever the pictures do.
##
## Songs come in any order; when all have been played they come again in other keys.

const FOLDER := "res://music"
const AHEAD := 0.16                 # seconds that are planned in advance: longer than a slow frame
const PAD := 0.25                   # silence in front of every sound
const VOICES := 64
const UP := 2                       # bars that a level lasts at least before it gets livelier
const DOWN := 4                     # and before it gets calmer
const PART := 8                     # bars
const SHIFTS := [2, -2, 3, -3, 1]   # halftones, for a song that comes again
const BUSES := ["kick", "drums", "bass", "left", "right", "tones", "lead"]

var genre := "":
	set(v):
		if v != "" and not v in genres(): v = ""
		if v == genre: return
		genre = v
		_silence()
		_open()
var loud := 0.6                     # 0 ... 1
var effort := 0.75                  # the watts as a share of the FTP
var next_cadence := 0.0             # after the change that is planned, 0 when nobody knows
var level := 0                      # what is played now
var rpm := 88.0                     # the cadence the beat follows
var bpm := 88.0                     # beats a minute now
var building := false
var on := false                     # whether it sounds
var plan := {}                      # the genre
var song := {}
var number := 0                     # of the song
var part := 0                       # of the song
var bar := 0                        # of the part
var step := 0                       # of the bar
var played := 0                     # notes, for the tests

var _kit := {}                      # sound -> AudioStreamWAV
var _heights := {}                  # "pow a" -> its notes, lowest first
var _raw := PackedByteArray()       # all notes, 8 bytes each
var _bars := {}                     # number of a bar -> its notes in 16 steps
var _players := {}                  # bus -> AudioStreamPlayer
var _clock := AudioStreamPlayer.new()
var _glue: AudioEffectCompressor
var _echo: AudioEffectDelay
var _filter: AudioEffectLowPassFilter
var _was := 0.0
var _now := 0.0                     # seconds of sound so far, exactly in step with the notes
var _due := 0.0                     # when the next step sounds
var _want := 0                      # the level that is asked for
var _soon := 0                      # and the one after the next change
var _left := INF                    # seconds until then
var _since := 0                     # bars on this level
var _hit := false                   # a new part begins with the next beat
var _skip := false
var _up := 0                        # how far the build-up is, in steps
var _fall := -1                     # how far the way down is, in steps
var _way := []                      # its bars
var _from := 88.0                   # the tempo it began with
var _queue := []                    # songs still to come
var _past := []                     # the last songs
var _heard := {}                    # song -> how often
var _shift := 0
var _ready_notes := []             # [when, note], not yet given to the engine
var _held := {}                     # line -> its last note, see _ends
var _ends := []                     # notes that end: {voice, player, at, fade, loud}
var _fade := 0.0
var _drive := 0.5                   # 0 calm ... 1 all out, follows the effort smoothly
var _duck := 1.0
var _still := 0.0                   # seconds without pedalling
var _dropped := false               # the new part has begun, a moment before the plan changes
var _legs := false                  # a beat for each leg
var _steady := 88.0
var _asked := 88.0                  # the cadence without any delay


static func genres() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(FOLDER): if f.get_extension() == "notes": out.append(f.get_basename())
	return out


static func name_of(id: String) -> String:
	return "Drum and Bass" if id == "drumbass" else id.capitalize()


## The level for a share of the FTP. It takes a little less to stay on a level than to get there.
static func level_for(share: float, before := 0) -> int:
	var out := 0
	for i in 3: if share >= [0.58, 0.78, 0.95][i] - (0.05 if before > i else 0.0): out = i + 1
	return out


func _ready() -> void:
	_glue = AudioEffectCompressor.new()
	_glue.threshold = -10.0
	_glue.ratio = 1.8
	_glue.attack_us = 12000.0
	_glue.release_ms = 180.0
	var top := AudioEffectHardLimiter.new()
	top.ceiling_db = -1.0
	_bus("Music", "Master", [_glue, top])
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = 18000.0
	_echo = AudioEffectDelay.new()
	_echo.dry = 1.0
	_echo.tap1_pan = 0.5
	_echo.tap1_level_db = -15.0
	_echo.tap2_pan = -0.5
	_echo.tap2_level_db = -20.0
	_echo.feedback_active = false
	var hall := AudioEffectReverb.new()
	hall.room_size = 0.6
	hall.damping = 0.5
	hall.hipass = 0.3
	hall.wet = 0.12
	hall.dry = 0.95
	_bus("MusicKick", "Music", [])
	_bus("MusicDrums", "Music", [])
	_bus("MusicBass", "Music", [_pump(-20.0, 3.5, 110.0)])
	for side: Array in [["MusicLeft", -0.85], ["MusicRight", 0.85]]:
		var pan := AudioEffectPanner.new()
		pan.pan = side[1]
		_bus(side[0], "Music", [pan])
	_bus("MusicTones", "Music", [_filter, _pump(-22.0, 2.6, 170.0)])
	_bus("MusicLead", "Music", [_echo, hall, _pump(-20.0, 1.6, 150.0)])
	for bus: String in BUSES:
		var player := AudioStreamPlayer.new()
		var many := AudioStreamPolyphonic.new()
		many.polyphony = VOICES
		player.stream = many
		player.bus = "Music" + bus.capitalize()
		add_child(player)
		_players[bus] = player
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


## The bass drum of the machines pushes the rest down for a moment. Rock has no instruments on that bus, so nothing happens there.
func _pump(from: float, ratio: float, back: float) -> AudioEffectCompressor:
	var c := AudioEffectCompressor.new()
	c.threshold = from
	c.ratio = ratio
	c.attack_us = 1500.0
	c.release_ms = back
	c.sidechain = &"MusicKick"
	return c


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
	_heights.clear()
	_bars.clear()
	_raw.clear()
	plan = {}
	song = {}
	if genre == "": return
	var f := FileAccess.open("%s/%s.notes" % [FOLDER, genre], FileAccess.READ)
	plan = JSON.parse_string(f.get_line())
	_raw = f.get_buffer(f.get_length() - f.get_position()).decompress(int(plan.size), FileAccess.COMPRESSION_DEFLATE)
	var need := {}
	for i: Dictionary in plan.instruments: need[i.sound] = true
	var have := {}                          # which kit an instrument is from
	for kit: String in plan.kits: _load(kit, need, have)
	for family: String in _heights: _heights[family].sort()
	_glue.gain = plan.get("gain", 0.0)
	_queue.clear()
	_past.clear()
	_heard.clear()
	_next_song()


func _load(kit: String, need: Dictionary, have: Dictionary) -> void:
	var f := FileAccess.open("%s/%s.kit" % [FOLDER, kit], FileAccess.READ)
	var index: Dictionary = JSON.parse_string(f.get_line())
	var from := f.get_position()
	for what: String in index:
		var instrument := what.get_slice("_", 0)
		if not need.has(instrument) or have.get(instrument, kit) != kit: continue
		have[instrument] = kit
		var e: Array = index[what]             # rate, first byte, bytes, stereo
		var s := AudioStreamWAV.new()
		s.format = AudioStreamWAV.FORMAT_QOA
		s.mix_rate = int(e[0])
		s.stereo = e[3] > 0.5
		f.seek(from + int(e[1]))
		s.data = f.get_buffer(int(e[2]))
		_kit[what] = s
		var height := what.get_slice("_", 1) if "_" in what else ""
		if height == "": continue
		var family := "%s %s" % [what.get_slice("_", 0), height.lstrip("0123456789")]
		if not _heights.has(family): _heights[family] = []
		if not height.to_int() in _heights[family]: _heights[family].append(height.to_int())


func _begin(which: int) -> void:
	number = posmod(which, plan.songs.size())
	song = plan.songs[number]
	_shift = 0
	part = 0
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
	_past.append(which)
	if _past.size() > 40: _past.pop_front()
	var before: int = _heard.get(which, 0)
	_heard[which] = before + 1
	if before > 0: _shift = SHIFTS[(which + before) % SHIFTS.size()]


## The rider wants this song, or the one before.
func want(which: int) -> void:
	if plan.is_empty(): return
	coming()
	_queue.erase(which)
	_queue.push_front(which)
	skip()


func back() -> void:
	if _past.size() < 2: return
	_past.pop_back()                 # this one
	want(_past.pop_back())


## The rider wants another song: it begins with the next beat. Gives back its name.
func skip() -> String:
	if plan.is_empty(): return ""
	var which := coming()
	if on: _skip = true
	else: _next_song()
	return plan.songs[which].name


## Every frame. energy 0 ... 3, cadence of the rider or of the workout, soon: seconds until the plan changes to the level `then`.
func update(dt: float, playing: bool, energy: int, cadence: float, soon := INF, then := 0, speaking := false) -> void:
	var wanted := playing and genre != "" and loud > 0.01
	if wanted and not on: _start(energy, cadence)
	_fade = move_toward(_fade, 1.0 if wanted else 0.0, dt * (4.0 if wanted else 1.6))
	if on and _fade <= 0.0: _silence()
	if not on: return
	_duck = lerpf(_duck, 0.32 if speaking else 1.0, 1.0 - exp(-dt * (9.0 if speaking else 2.5)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(loud * loud * _fade * _duck, 0.0001)) + lerpf(-4.5, 0.0, _drive))
	follow(dt, energy, cadence, soon, then)
	_colour(dt)
	_time()
	while _due < _now + AHEAD:
		if _due < _now - 0.3: _due = _now + 0.02         # the game stood still: go on from here
		for n: Array in notes(): _ready_notes.append([_due + n[4], n])
		_due += next_step()
	for i in range(_ready_notes.size() - 1, -1, -1):          # the late ones of a step wait for the next frame
		if _ready_notes[i][0] < _now + AHEAD:
			_strike(_ready_notes[i][1], _ready_notes[i][0])
			_ready_notes.remove_at(i)
	_end_notes()


## What the ride asks for.
func follow(dt: float, energy: int, cadence: float, soon := INF, then := 0) -> void:
	_dropped = _dropped and soon < 2.0
	if _dropped and next_cadence >= 30.0: cadence = next_cadence
	_asked = cadence
	_still = _still + dt if cadence < 30.0 else 0.0
	_want = clampi(energy, 0, 3) if _still < 5.0 else 0
	if cadence >= 30.0:
		_steady = lerpf(_steady, cadence, 1.0 - exp(-dt / 4.0))
		if absf(_steady - rpm) > 2.0: rpm = _steady        # small changes would only make the beat nervous
	var goal := beat_of(rpm)
	if _fall >= 0: bpm = _from * pow(goal / _from, smoothstep(0.0, 0.85, float(_fall) / (16 * _way.size())))
	elif not (_hit and _want < level): bpm = goal if absf(goal - bpm) > 30.0 else move_toward(bpm, goal, dt * 3.0)
	_soon = then
	_left = soon
	building = then >= 2 and then > level and soon < 2.0 * 240.0 / bpm
	if building: _fall = -1


## Beats a minute for a cadence: one for each turn of the pedals, or one for each leg when that would be too slow. Calm music may be slow.
func beat_of(cadence: float) -> float:
	var calm := (_want if _hit else level) == 0
	_legs = cadence < (50.0 if calm else float(plan.get("legs_below", 72.0))) + (2.0 if _legs else -2.0)
	return clampf(cadence * (2.0 if _legs else 1.0), 52.0, 190.0)


## The plan has changed: the new part begins with the next beat, wherever the bar is.
func hit() -> void:
	_hit = _want != level or _since > 0        # unless the build-up has just brought it
	_dropped = false
	if _asked < 30.0: return
	if _hit and _want < level:                 # down it goes slowly
		_steady = _asked
		rpm = _asked
	else: _tempo(_asked)


## Begins the bars that lead down, if it is a long way: all four, or two when it soon gets hard again.
func _sink(to: int) -> bool:
	if to >= level or level - to < 2 and to > 0: return false
	_from = bpm
	_fall = 0
	_way = [song.fall[0], song.fall[3]] if _soon >= 2 and _left < 25.0 else song.fall
	_go("V")
	return true


## The new tempo at once.
func _tempo(cadence: float) -> void:
	_steady = cadence
	rpm = cadence
	bpm = beat_of(rpm)


func _start(energy: int, cadence: float) -> void:
	for p: String in _players: _players[p].play()
	_clock.play()
	on = true
	_was = 0.0
	_now = 0.0
	_due = 0.12
	_steady = cadence if cadence >= 30.0 else rpm
	rpm = _steady
	level = clampi(energy, 0, 3)
	bpm = beat_of(rpm)
	_since = 0
	bar = 0
	step = 0
	_drive = clampf((effort - 0.45) / 0.6, 0.0, 1.0)


func _silence() -> void:
	for p: String in _players: _players[p].stop()
	_clock.stop()
	on = false
	_ready_notes.clear()
	_fall = -1
	_held.clear()
	_ends.clear()


func _time() -> void:
	var at := _clock.get_playback_position()
	_now += at - _was if at >= _was else at - _was + 10.0
	_was = at


## The echo keeps to the beat. Electronic music opens its filter with the effort, and all the way during a build-up.
func _colour(dt: float) -> void:
	var beat := 60000.0 / bpm
	while beat > 750.0: beat *= 0.5
	if absf(_echo.tap1_delay_ms - beat * 0.75) > 4.0:
		_echo.tap1_delay_ms = beat * 0.75
		_echo.tap2_delay_ms = beat * 1.5
	_echo.tap1_level_db = -10.0 if song.get("echo", false) else -15.0
	_echo.tap2_level_db = -14.0 if song.get("echo", false) else -20.0
	_drive = lerpf(_drive, clampf((effort - 0.45) / 0.6, 0.0, 1.0), 1.0 - exp(-dt / (4.0 if _fall >= 0 else 1.5)))
	for bus: String in ["MusicKick", "MusicDrums", "MusicLeft", "MusicRight"]: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), lerpf(-2.0, 0.5, _drive))
	var open: Array = plan.get("filter", [18000, 18000, 18000, 18000])
	var where := _drive * 3.0
	var to := 16000.0 if building else lerpf(open[int(where)], open[mini(int(where) + 1, 3)], where - int(where))
	_filter.cutoff_hz = _filter.cutoff_hz * pow(to / _filter.cutoff_hz, 1.0 - exp(-dt * (0.8 if building else 2.0)))


## Seconds to the next step; and moves on to it.
func next_step() -> float:
	step += 1
	if _fall >= 16 * _way.size():
		_fall = -1
		bar = -1                # the calm part begins
	if step >= 16:
		step = 0
		bar += 1
		_since += 1
		if bar >= PART:
			bar = 0
			part += 1
			if part >= song.parts.size(): _next_song()
	return 15.0 / bpm


## The next part of one of these kinds, in this song or the next one.
func _go(kinds: String) -> void:
	part += 1
	while part < song.parts.size() and not song.parts[part].kind in kinds: part += 1
	if part >= song.parts.size():
		_next_song()
		while part < song.parts.size() - 1 and not song.parts[part].kind in kinds: part += 1
	bar = 0
	step = 0
	_since = 0


## The notes of this step: [bus, sound, volume in dB, pitch, seconds late, line, seconds long or 0, seconds to fade].
func notes() -> Array:
	var out := []
	var left := _left - (_due - _now)               # until the plan changes, from this step on
	if building and step % 4 == 0: _up = 32 - roundi(left / (60.0 / bpm)) * 4       # the change is nearest to this beat when it gets to 32
	var drop := building and _up >= 32 and step % 4 == 0
	if (_hit or drop or _skip) and step % 4 == 0:
		var other := _skip
		var down := false
		_fall = -1
		if not other and not drop: down = _sink(_want)
		_skip = false
		_hit = false
		level = _soon if drop else level if other else _want
		building = false
		_dropped = drop
		if drop and next_cadence >= 30.0: _tempo(next_cadence)
		if other: _next_song()
		if other and level < 2: _since = 0
		elif other: _go("C")
		elif not down: _go("C" if level > 1 else "VB")
		if level > 1: for what: String in plan.accent: out.append(["drums", what, -3.0, 1.0, 0.0, "", 0.0, 0.0])
	elif step == 0 and _want != level and not building and _since >= (UP if _want > level else DOWN):
		if _want > level: for what: String in plan.accent.slice(0, 1): out.append(["drums", what, -4.0, 1.0, 0.0, "", 0.0, 0.0])
		_sink(_want)
		level = _want
		_since = 0
	var which: int
	var at := step
	if building and _up >= 0:
		at = _up % 16
		which = int(song.build[clampi(_up / 16, 0, 1)])
		_up += 1
	elif _fall >= 0:
		which = int(_way[mini(_fall / 16, _way.size() - 1)])
		_fall += 1
	else: which = int(song.parts[part].levels[4 if level == 3 and _legs else level][bar])
	var long := 15.0 / bpm / 240.0                  # seconds for a 3840th of a bar
	if _fall >= 0: long *= 1.0 + 0.25 * clampf(bpm / beat_of(rpm) - 1.0, 0.0, 1.0)      # it gets slower while they sound
	for n: PackedInt32Array in _bar(which)[at]: _note(out, n, long)
	return out


## The notes of a bar, by step.
func _bar(which: int) -> Array:
	if _bars.has(which): return _bars[which]
	if _bars.size() > 400: _bars.clear()
	var out := []
	for i in 16: out.append([])
	for i in range(int(plan.bars[which]), int(plan.bars[which + 1])):
		var k := i * 8
		var when := _raw.decode_u16(k)
		out[when / 240].append(PackedInt32Array([when % 240, _raw.decode_u16(k + 2), _raw[k + 4], _raw[k + 5], _raw.decode_s8(k + 6), _raw[k + 7]]))
	_bars[which] = out
	return out


## Plays the nearest recorded note a little faster or slower.
func _note(out: Array, n: PackedInt32Array, long: float) -> void:
	var i: Dictionary = plan.instruments[n[2]]
	var sound: String = i.sound
	var speed := 1.0
	var lasts := n[1] * long
	if n[3] > 0:
		var note := n[3] + _shift
		var best := 0
		for h: int in _heights["%s %s" % [sound, i.take]]: if best == 0 or absi(h - note) < absi(best - note): best = h
		sound = "%s_%d%s" % [sound, best, i.take]
		speed = pow(2.0, (note - best) / 12.0)
	if i.fade < 0.0:
		speed = clampf((_kit[sound].get_length() - PAD) / maxf(lasts, 0.1), 0.4, 3.0)
		lasts = 0.0
	out.append([i.bus, sound, n[4] * 0.5, speed, n[0] * long, "%d" % n[5] if n[5] > 0 else "", lasts, i.fade])


func has_sound(what: String) -> bool:
	return _kit.has(what)


func _strike(n: Array, at: float) -> void:
	var player: AudioStreamPlayer = _players[n[0]]
	var many: AudioStreamPlaybackPolyphonic = player.get_stream_playback()
	if n[5] != "" and _held.has(n[5]):
		_held[n[5]].at = minf(_held[n[5]].at, at)       # a string has one tone at a time
		_held[n[5]].fade = minf(_held[n[5]].fade, 0.03)
	AudioServer.lock()                     # nothing may be mixed between looking at the clock and starting the note
	_time()
	var wait := at - _now
	var id := many.play_stream(_kit[n[1]], maxf(PAD - wait * n[3], 0.0), n[2], n[3])
	AudioServer.unlock()
	if id == AudioStreamPlaybackPolyphonic.INVALID_ID: return
	played += 1
	if n[5] == "" and n[6] <= 0.0: return
	var e := {voice = id, player = many, at = at + n[6] if n[6] > 0.0 else INF, fade = maxf(n[7], 0.02), loud = n[2]}
	_ends.append(e)
	if n[5] != "": _held[n[5]] = e


## Lets notes fade that are over.
func _end_notes() -> void:
	for i in range(_ends.size() - 1, -1, -1):
		var e: Dictionary = _ends[i]
		if _now < e.at: 
			if e.at == INF and not e.player.is_stream_playing(e.voice): _ends.remove_at(i)
			continue
		var gone: float = (_now - e.at) / e.fade
		if gone < 1.3: e.player.set_stream_volume(e.voice, e.loud - 48.0 * gone)
		else:
			e.player.stop_stream(e.voice)
			_ends.remove_at(i)

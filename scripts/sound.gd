class_name Sound extends Node
## Everything one hears: tyres, wind, freewheel and chain, the surroundings, trams and cars, and the signs of the game.
## The sounds are made by tools/make_sounds.py. Loops play all the time and only change their loudness.

const LOOPS := ["tyre_asphalt", "tyre_loose", "tyre_stones", "wind", "freewheel", "chain", "brake", "city", "leaves", "water", "rain", "murmur", "crickets", "breeze"]
const BIRDS := ["bird1", "bird2", "bird3", "bird4", "great_tit"]
const FOREST := ["blackbird", "blackbird", "great_tit", "bird2", "bird3", "woodpecker", "cuckoo"]      # where many trees stand
const TYRES := ["tyre_asphalt", "tyre_loose", "tyre_stones"]     # in the order of Track.surface
const GONE := -60.0

var volume := 0.7:
	set(v):
		volume = clampf(v, 0.0, 1.0)
		AudioServer.set_bus_mute(0, volume < 0.01)
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume * volume, 0.0001)))
var levels := {}                   # loop -> how loud it is now, 0 ... 1
var urban := 0.0                   # 0 out in the fields ... 1 between houses
var woods := 0.0
var rain := 0.0                    # 0 ... 1
var river := 0.0                   # 1 at the water
var night := false
var winter := false                 # few birds sing
var murmur := 0.0                   # voices around, 0 ... 1; this and the next two come from Ambience
var crickets := 0.0
var breeze := 0.0                   # on a bridge over the river
var _loops := {}
var _once: Array[AudioStreamPlayer] = []
var _next := 0
var _bird := 3.0


static func stream(what: String, loop := false) -> AudioStreamWAV:
	var s: AudioStreamWAV = load("res://sounds/%s.wav" % what)
	if loop and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = roundi(s.get_length() * s.mix_rate)
	return s


func _ready() -> void:
	for what: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = stream(what, true)
		p.volume_db = GONE
		add_child(p)
		_loops[what] = p
		levels[what] = 0.0
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_once.append(p)
	volume = volume


## A single sound.
func play(what: String, loud := 1.0, pitch := 1.0) -> void:
	if not is_inside_tree():
		return
	var p := _once[_next]
	_next = (_next + 1) % _once.size()
	p.stream = stream(what)
	p.volume_db = linear_to_db(maxf(loud, 0.001))
	p.pitch_scale = pitch
	p.play()


## riding: the bicycle is heard; speed in m/s, cadence in rpm, surface as in Track, shelter 0 ... 1 behind somebody.
func update(dt: float, riding: bool, speed: float, cadence: float, surface: int, shelter: float, braking: bool) -> void:
	var fast := clampf(speed / 12.0, 0.0, 1.6)
	var want := {}
	for i in 3:
		want[TYRES[i]] = (0.10 + 0.9 * minf(fast, 1.0)) * [0.30, 0.75, 0.85][i] * minf(speed, 1.0) if riding and i == surface else 0.0
	want.wind = 0.75 * smoothstep(3.0, 17.0, speed) * (1.0 - 0.6 * shelter) if riding else 0.0
	var rolls := riding and cadence < 5.0 and speed > 0.6
	want.freewheel = 0.55 if rolls else 0.0
	want.chain = 0.13 + 0.12 * minf(cadence / 100.0, 1.0) if riding and cadence >= 5.0 else 0.0
	want.brake = 0.22 if riding and braking and speed > 2.0 else 0.0
	want.city = 0.06 + 0.40 * urban
	want.leaves = 0.05 + 0.30 * woods
	want.water = 0.45 * river
	want.rain = 0.40 * rain
	want.murmur = 0.20 * murmur * (1.0 - 0.5 * minf(fast, 1.0))
	want.crickets = 0.065 * crickets * (1.0 - 0.85 * urban)
	want.breeze = 0.26 * breeze
	for what: String in LOOPS:
		var soft: float = 14.0 if what in ["freewheel", "chain", "brake"] else 5.0 if what.begins_with("tyre") else 1.2
		levels[what] = lerpf(levels[what], want[what], 1.0 - exp(-dt * soft))
		var p: AudioStreamPlayer = _loops[what]
		var heard: bool = levels[what] > 0.002 and volume >= 0.01
		if heard != p.playing:
			if heard: p.play(randf() * p.stream.get_length())
			else: p.stop()
		p.volume_db = linear_to_db(maxf(levels[what], 0.001))
	for what: String in TYRES:
		_loops[what].pitch_scale = clampf(0.55 + speed / 14.0, 0.5, 1.9)
	_loops.wind.pitch_scale = clampf(0.75 + speed / 28.0, 0.7, 1.5)
	_loops.freewheel.pitch_scale = clampf(speed / 5.5, 0.12, 3.0)      # 24 clicks for each turn of the wheel would be a buzz: every second one
	_loops.chain.pitch_scale = clampf(0.6 + cadence / 200.0, 0.6, 1.3)
	_bird -= dt
	if _bird < 0.0 and rain > 0.0: _bird = 5.0
	if _bird < 0.0:
		_bird = randf_range(2.0, 7.0) * (1.0 + 2.5 * urban) * (4.0 if night else 1.0) * (3.0 if winter else 1.0)
		if river > 0.4 and randf() < 0.5:
			play("gull", randf_range(0.08, 0.22), randf_range(0.9, 1.1))
		elif night and woods > 0.55:
			play("owl", randf_range(0.05, 0.14), randf_range(0.92, 1.06))
		elif woods > 0.5 and not winter:
			play(FOREST.pick_random(), randf_range(0.05, 0.20), randf_range(0.93, 1.08))
		else:
			play(BIRDS.pick_random(), randf_range(0.05, 0.22), randf_range(0.88, 1.15))


## What the surroundings sound like at p (city metres).
func listen(net: Streets, p: Vector2) -> void:
	var town := 0.0
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(90.0)):
		var way := net.sway[s]
		if net.kind[way] <= 7 or net.kind[way] == 14:
			town += minf(net.flat(net.sa[s]).distance_to(net.flat(net.sb[s])), 90.0) * (1.0 if net.walk_r[way] + net.walk_l[way] > 0 else 0.35)
	urban = clampf(town / 700.0, 0.0, 1.0)
	woods = clampf(net.trees_in(Rect2(p, Vector2.ZERO).grow(50.0)).size() / 40.0, 0.0, 1.0) * (1.0 - 0.5 * urban) + 0.3 * (1.0 - urban)

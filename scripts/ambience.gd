class_name Ambience extends RefCounted
## What one hears of the place around the rider: voices where people sit, calls of the animals that are really there, church bells on the hour,
## a ship's horn, tram wheels in a bend, wind on the bridges, crickets on summer nights. Quiet, and never two of them at once. Belongs to Life.

const CALLS := {"goose": ["goose", 0.20], "nile_goose": ["goose", 0.14], "duck": ["duck", 0.20], "cow": ["cow", 0.26], "sheep": ["sheep", 0.20], "pigeon": ["pigeon", 0.11], "gull": ["gull", 0.14]}
const BELLS := 480.0                    # metres a church bell carries

var life: Life
var churches := PackedVector2Array()
var strokes := 0                        # still to come
var strike_loud := 0.0
var strike_pitch := 1.0
var _rung := -1                         # the quarter of an hour rung last
var _strike := 0.0
var _call := 6.0
var _horn := 50.0
var _squeal := 0.0
var _bark := 20.0
var _slow := 0.0


func _init(owner_life: Life) -> void:
	life = owner_life


func update(dt: float) -> void:
	var sound := life.sound
	if sound == null: return
	var here := Vector2(life._here.x, life._here.z)
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.6
		_listen(sound, here)
	_ring_bells(sound, here, dt)
	_call -= dt
	if _call < 0.0:
		_call = randf_range(5.0, 13.0)
		_animal(sound, here)
	_bark -= dt
	if _bark < 0.0:
		_bark = randf_range(25.0, 70.0)
		for w in life.crowd.dogs:
			if w.gap < 35.0:
				sound.play("dog", 0.16 * _near(w.gap, 35.0), [1.0, 1.35, 0.8, 1.15, 1.25, 0.9][w.dog])
				break
	_horn -= dt
	if _horn < 0.0:
		_horn = randf_range(110.0, 260.0)
		for k: int in life.ships:
			var gap := (life.ships[k] as Node3D).position.distance_to(life._here)
			if gap < 1200.0:
				sound.play("ship_horn", 0.34 * _near(gap, 1500.0), [1.0, 0.84, 0.92][k % 3])
				break
	_squeal -= dt
	if _squeal < 0.0: _tram_wheels(sound)


static func _near(gap: float, far: float) -> float:
	return pow(clampf(1.0 - gap / far, 0.0, 1.0), 1.4)


func _listen(sound: Sound, here: Vector2) -> void:
	var talk := 0.0
	for w in life.crowd.people:
		if w.gap < 40.0 and w.legs != Folk.Legs.JOG: talk += _near(w.gap, 40.0) * (1.0 if w.path == null else 0.4)
	sound.murmur = clampf(talk / 9.0, 0.0, 1.0)
	var weather := life.weather
	var summer: bool = weather.get("autumn", 0.0) + weather.get("snow", 0.0) + weather.get("wet", 0.0) < 0.05
	sound.crickets = smoothstep(0.35, 0.9, life.dim) if summer else 0.0
	sound.winter = weather.get("snow", 0.0) > 0.3
	var over := 0.0
	if life.river > 0.6:
		for s in life.net.inside(Rect2(here, Vector2.ZERO).grow(9.0)):
			if life.net.has_flag(s, Streets.BRIDGE) and life.net.height_on(s, 0.5) < life._here.y + 3.0: over = 1.0
	sound.breeze = over


## Full hours are struck, one stroke at half past, by the clock on the wall and not by the light in the game.
func _ring_bells(sound: Sound, here: Vector2, dt: float) -> void:
	if strokes > 0:
		_strike -= dt
		if _strike <= 0.0:
			_strike = 2.3
			strokes -= 1
			sound.play("church_bell", strike_loud, strike_pitch)
		return
	var now := Time.get_time_dict_from_system()
	var quarter: int = now.hour * 4 + now.minute / 15
	if quarter == _rung: return
	var begins: bool = _rung >= 0 and now.minute % 30 < 2
	_rung = quarter
	if begins: ring(here, 1 if now.minute >= 30 else (now.hour + 11) % 12 + 1)


## The nearest church strikes so many times, if it is in earshot. Every church has a bell of its own pitch.
func ring(here: Vector2, times: int) -> bool:
	if churches.is_empty():
		for c: Array in Things.shared().life.get("churches", []): churches.append(Vector2(c[0], c[1]))
	var best := BELLS
	for c in churches:
		if c.distance_to(here) < best:
			best = c.distance_to(here)
			strike_pitch = 0.84 + 0.05 * (hash(c) % 8)
	if best >= BELLS: return false
	strokes = times
	strike_loud = 0.08 + 0.20 * _near(best, BELLS)
	_strike = 0.0
	return true


func _animal(sound: Sound, here: Vector2) -> void:
	var about := life.animals.beasts.filter(func(b: Animals.Beast) -> bool: return CALLS.has(b.what) and Vector2(b.pos.x, b.pos.z).distance_to(here) < 75.0)
	if about.is_empty(): return
	var b: Animals.Beast = about.pick_random()
	var call: Array = CALLS[b.what]
	var loud: float = call[1] * _near(Vector2(b.pos.x, b.pos.z).distance_to(here), 85.0)
	if loud > 0.02: sound.play(call[0], loud, randf_range(0.92, 1.08) * (1.12 if b.what == "nile_goose" else 1.0))


func _tram_wheels(sound: Sound) -> void:
	for m in life.trams:
		var gap := m.path.at(m.s).distance_to(life._here)
		if gap > 60.0 or m.speed < 2.0 or m.s < 16.0: continue
		var a := m.path.at(m.s) - m.path.at(m.s - 7.0)
		var b := m.path.at(m.s - 8.0) - m.path.at(m.s - 15.0)
		if absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))) < 0.17: continue
		sound.play("tram_squeal", 0.15 * _near(gap, 70.0), randf_range(0.94, 1.06))
		_squeal = randf_range(4.0, 9.0)
		return

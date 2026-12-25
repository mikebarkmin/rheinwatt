class_name Crowd extends Node3D
## Everybody on foot around the rider: walkers alone, in pairs, with a child, a pram, a rollator or a dog, joggers by the river, people who sit at
## café tables and on benches, wait at stops, chat, or lie in the grass. They turn up out of sight, look at the rider, and some wave.
## More of them where the city is busy (busy in city/map/life.json). A child of Life, which gives the clock, the network and the way of the rider.

const WALKING := 78                     # at the same time
const STILL := 72
const NEAR := 130.0                     # walkers are only made this close
const SEEN := 105.0                     # those who sit or stand
const FACES := 21.0                     # metres from which on the simple figure will do
const SHADES := 48.0
const STROLL := {14: 1.0, 17: 0.35, 18: 0.10, 15: 0.06, 16: 0.03, 7: 0.25, 5: 0.22, 4: 0.22, 3: 0.20, 2: 0.14}     # kind -> how much people like it


class Walker:
	var path: Life.Path                 # null: stays where it is
	var with: Walker                    # walks beside that one
	var beside := 0.0
	var behind := 0.0
	var s := 0.0
	var pace := 1.3
	var full := 1.3
	var pos := Vector3.ZERO
	var home := Vector3.ZERO            # of one who stays
	var turn := 0.0
	var way := 0.0                      # turn while standing
	var phase := 0.0
	var swing := 1.0
	var look: Folk.Look
	var packed := Color.WHITE
	var legs := 0
	var arms := 0                       # what they mostly do
	var now := 0                        # and at the moment
	var ease := 0.0
	var head := 0.0
	var glance := 0.0                   # where they look when nobody comes
	var greets := false
	var wave := 0.0                     # seconds left
	var place := -1                     # the seat: thing * 8 + number, or below -1 a group on the grass
	var dog := -1
	var gap := 0.0                      # metres from the rider
	var owed := 0.0                     # seconds: far away every third picture is enough
	var gone := false


var life: Life
var people: Array[Walker] = []
var want := 0.0
var walking := 0
var still := 0
var dogs: Array[Walker] = []            # who has one on the lead
var _rng: RandomNumberGenerator
var _wait := 0.0
var _wait_far := 0.0
var _wait_still := 0.0
var _segs := PackedInt32Array()         # where people may turn up, and how likely
var _odds := PackedFloat32Array()
var _busy := {}                         # cell of 64 m -> 1 ... 9
var _taken := {}                        # seats and groups in use
var _around := {}                       # cell of 3 m -> [x, z, radius] of what stands there
var _drawn: Array[MultiMeshInstance3D] = []      # near, far, shadows
var _luck := 0
var _turn := 0
var _dress: Dictionary = {}


func _init(owner_life: Life) -> void:
	life = owner_life
	_rng = life._rng
	_luck = _rng.randi() % 100000
	for i in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Folk.figure(i == 0)
		mm.instance_count = WALKING + STILL + 12
		mm.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = Folk.shadow_paint() if i == 2 else Folk.paint()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if i == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120)) if i == 2 else AABB(Vector3(-300, -60, -300), Vector3(600, 160, 600))
		add_child(n)
		_drawn.append(n)


func clear() -> void:
	people.clear()
	dogs.clear()
	_taken.clear()
	_around.clear()
	want = 0.0
	walking = 0
	still = 0
	_wait = 0.0
	_wait_far = 0.0
	_wait_still = 0.0
	for i in _drawn: i.multimesh.visible_instance_count = 0


# --- the place and the day

func busy(p: Vector2) -> int:
	if _busy.is_empty():
		var cells: Dictionary = Things.shared().life.get("busy", {"0,0": 0})
		for k: String in cells:
			var at := k.split(",")
			_busy[Vector2i(int(at[0]), int(at[1]))] = int(cells[k])
	return _busy.get(Vector2i((p / 64.0).floor()), 0)


func _cold() -> float:
	var w := life.weather
	return maxf(float(w.get("snow", 0.0)) * 1.4, maxf(float(w.get("autumn", 0.0)) * 0.45, float(w.get("wet", 0.0)) * 0.2))


func _rain() -> bool: return life.weather.get("wet", 0.0) > 0.5


## Height of the drawn ground, -INF where it is not loaded.
func ground(p: Vector2) -> float:
	var chunk: Node3D = life.loaded.get(Vector2i((p / ChunkBuilder.SIZE).floor()))
	if chunk == null: return -INF
	var v: PackedVector3Array = chunk.get_meta("heights")
	var q := p.posmod(ChunkBuilder.SIZE) / ChunkBuilder.Q
	var i := mini(int(q.x), ChunkBuilder.N - 1)
	var j := mini(int(q.y), ChunkBuilder.N - 1)
	var o := j * (ChunkBuilder.N + 1) + i
	return lerpf(lerpf(v[o].y, v[o + 1].y, q.x - i), lerpf(v[o + ChunkBuilder.N + 1].y, v[o + ChunkBuilder.N + 2].y, q.x - i), q.y - j)


## Is it grass there, with room for a blanket? Not on a way, in a house or on a steep bank.
func meadow(p: Vector2, room: float) -> bool:
	var c: Variant = _tone(p)
	if c == null or c.a > 0.5 and (c.g < c.r * 1.12 or c.g < c.b * 1.25): return false
	var y := ground(p)
	for k in 4:
		if absf(ground(p + Vector2.from_angle(k * PI / 2.0) * room) - y) > room * 0.22: return false
	for s in life.net.inside(Rect2(p, Vector2.ZERO).grow(room + 3.0)):
		var way := life.net.sway[s]
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, life.net.flat(life.net.sa[s]), life.net.flat(life.net.sb[s]))) < life.net.width[way] / 20.0 + room: return false
	return not indoors(p)


## Neither grass nor water.
func _paved(p: Vector2) -> bool:
	var c: Variant = _tone(p)
	return c != null and c.a > 0.5 and c.g < c.r * 1.08 and c.b < c.r * 1.12


func _tone(p: Vector2) -> Variant:
	var chunk: Node3D = life.loaded.get(Vector2i((p / ChunkBuilder.SIZE).floor()))
	if chunk == null or not chunk.has_meta("ground"): return null
	var q := (p.posmod(ChunkBuilder.SIZE) * (OsmLand.PX / ChunkBuilder.SIZE)).floor()
	return (chunk.get_meta("ground") as Image).get_pixel(mini(int(q.x), OsmLand.PX - 1), mini(int(q.y), OsmLand.PX - 1))


func indoors(p: Vector2) -> bool:
	var chunk: Node3D = life.loaded.get(Vector2i((p / ChunkBuilder.SIZE).floor()))
	if chunk == null: return true
	for ring: PackedVector2Array in chunk.get_meta("rings"):
		if ring[0].distance_to(p) < 90.0 and Geometry2D.is_point_in_polygon(p, ring): return true
	return false


# --- every frame

func update(dt: float) -> void:
	if not is_same(_dress, life.weather):           # other weather, other clothes
		clear()
		_dress = life.weather
	_wait -= dt
	_wait_far -= dt
	_wait_still -= dt
	var here := life._here
	if _wait_far <= 0.0:
		_wait_far = 2.0
		_look_around()
	if _wait_still <= 0.0:
		_wait_still = 0.7
		_sit_down()
	var fresh := walking == 0
	if walking < int(want) and (fresh or _wait <= 0.0):
		_wait = 0.16
		for i in (int(want) if fresh else 1):
			if walking < WALKING: _new_walker(0.0 if fresh else 85.0)
	_turn += 1
	var count := [0, 0, 0]
	walking = 0
	still = 0
	dogs.clear()
	var eye := Vector2(here.x, here.z)
	for i in range(people.size() - 1, -1, -1):
		var w := people[i]
		w.owed += dt
		if w.gap < 50.0 or (i + _turn) % 3 == 0:
			if w.path or w.with: _walk(w, w.owed)
			else: _stay(w, w.owed)
			w.owed = 0.0
		var gap := Vector2(w.pos.x, w.pos.z).distance_to(eye)
		w.gap = gap
		if w.path or w.with:
			if gap > NEAR + 25.0 or gap < 0.9 and not life._way.is_empty() or walking > int(want) + 12: w.gone = true
		elif gap > SEEN + 25.0: w.gone = true
		if w.with and w.with.gone: w.gone = true
		if w.gone:
			if w.place != -1: _taken.erase(w.place)
			people.remove_at(i)
			continue
		if w.path or w.with: walking += 1
		else: still += 1
		if w.dog >= 0: dogs.append(w)
		if gap < 50.0: _look(w, eye, gap, dt)
		var stand := Transform3D(Basis(Vector3.UP, w.turn).scaled_local(Vector3(w.look.wide, 1.0, w.look.wide) * w.look.tall), w.pos - here)
		var does := Color(w.phase, w.swing, w.legs + 4 * w.now + w.ease * 0.94, w.head)
		var kind := 0 if gap < FACES else 1
		for k: int in ([kind, 2] if gap < SHADES else [kind]):
			var mm := _drawn[k].multimesh
			mm.set_instance_transform(count[k], stand)
			mm.set_instance_color(count[k], w.packed)
			mm.set_instance_custom_data(count[k], does)
			count[k] += 1
	for k in 3:
		_drawn[k].multimesh.visible_instance_count = count[k]
		_drawn[k].position = here


func _walk(w: Walker, dt: float) -> void:
	var to: Vector3
	var lead := w.with if w.with else w
	if w.with == null:
		w.path.reach(w.s + 4.0)
		if not w.path.open and w.s > w.path.cum[-1] - 0.5:      # back again
			w.path = Life.Path.new(life.net, w.path.seg, w.path.node, _good_walk, w.path.aside, 0.8)
			w.s = 0.0
	var close := Vector2(w.pos.x - life._here.x, w.pos.z - life._here.z).length() < 100.0
	if w.with == null:
		# in the way of the rider: step aside and wait until they have passed, never cross right in front of them
		var held := false
		if close:
			var x := w.path.at(w.s + 0.9)
			for k in mini(16, life._way.size()):
				var q := life._way[k]
				if absf(q.y - x.y) < 2.5 and Vector2(q.x - x.x, q.z - x.z).length() < 1.6: held = true
		w.pace = move_toward(w.pace, 0.0 if held else w.full, dt * (4.0 if held else 1.0))
		w.s += w.pace * dt
		to = w.path.at(w.s)
	else:
		to = lead.path.at(maxf(lead.s - w.behind, 0.0))
		var on := lead.path.at(lead.s - w.behind + 0.5) - lead.path.at(maxf(lead.s - w.behind - 0.5, 0.0))
		on.y = 0.0
		if on.length() > 0.1:
			on = on.normalized()
			to += Vector3(-on.z, 0, on.x) * w.beside
		w.pace = lead.pace
	for t: Vector3 in _around.get(Vector2i(floori(to.x / 3.0), floori(to.z / 3.0)), []):      # round tables and lamp posts
		var off := Vector2(to.x - t.x, to.z - t.y)
		if off.length() < t.z and off.length() > 0.01:
			off = off.normalized() * t.z
			to = Vector3(t.x + off.x, to.y, t.y + off.y)
	_step(w, to, close, dt)


func _step(w: Walker, to: Vector3, close: bool, dt: float) -> void:
	var near := 1.45
	if close:                                           # step aside for the rider
		for q in life._way:
			var off := Vector2(to.x - q.x, to.z - q.z)
			if absf(off.x) < near and absf(q.y - to.y) < 2.5 and off.length() < near:
				near = off.length()
				var stands := Vector2(w.pos.x - q.x, w.pos.z - q.z)          # to the side they are on, not across
				var out := stands.normalized() if stands.length() > 0.05 and stands.length() < 5.0 else off / near if near > 0.05 else Vector2(1, 0)
				to = Vector3(q.x + out.x * 1.45, to.y, q.z + out.y * 1.45)
	var last := w.pos
	w.pos = w.pos.move_toward(to, dt * ((3.2 if w.gap > 14.0 else 5.0) if near < 1.45 else maxf(w.pace * 1.7, 1.6))) if w.pos != Vector3.ZERO else to
	w.pos.y = lerpf(w.pos.y, to.y, 1.0 - exp(-dt * 8.0))
	var went := Vector2(w.pos.x - last.x, w.pos.z - last.z)
	if went.length() > 0.2 * dt and last != Vector3.ZERO: w.turn = lerp_angle(w.turn, atan2(-went.x, -went.y), 1.0 - exp(-dt * 6.0))
	w.swing = lerpf(w.swing, clampf(went.length() / maxf(dt, 0.001) / (2.0 if w.legs == Folk.Legs.JOG else 1.0), 0.0, 1.0), 1.0 - exp(-dt * 7.0))
	var stride := (2.25 if w.legs == Folk.Legs.JOG else 0.95 if w.look.old else 1.42) * w.look.tall
	w.phase = fmod(w.phase + (went.length() if last != Vector3.ZERO else 0.0) / stride * TAU, TAU)


func _stay(w: Walker, dt: float) -> void:
	if w.legs == Folk.Legs.SIT or w.legs == Folk.Legs.GRASS: return
	_step(w, w.home, life._off_way(w.home) < 1.5 or w.pos != w.home, dt)
	if w.swing < 0.15: w.turn = lerp_angle(w.turn, w.way, 1.0 - exp(-dt * 3.0))


## The head follows the rider who comes past; some lift a hand.
func _look(w: Walker, eye: Vector2, gap: float, dt: float) -> void:
	var to := w.glance * sin(life._clock * 0.31 + w.home.x + w.beside * 3.0 + w.look.top)
	if gap < 15.0:
		var a := wrapf(atan2(-(eye.x - w.pos.x), -(eye.y - w.pos.z)) - w.turn, -PI, PI)
		if absf(a) < 1.9:
			to = clampf(a, -1.05, 1.05)
			if w.greets and gap < 12.0:
				w.greets = false
				w.wave = 2.4
	w.head = lerpf(w.head, to, 1.0 - exp(-dt * 5.0))
	w.wave = maxf(w.wave - dt, 0.0)
	var goal := Folk.Arms.WAVE as int if w.wave > 0.0 else w.arms
	if w.now != goal:
		w.ease = move_toward(w.ease, 0.0, dt * 4.0)
		if w.ease <= 0.0: w.now = goal
	else: w.ease = move_toward(w.ease, 1.0, dt * 3.5)


# --- who turns up

func _look_around() -> void:
	var net := life.net
	_segs.clear()
	_odds.clear()
	var sum := 0.0
	var c := Vector2(life._here.x, life._here.z)
	for s in net.inside(Rect2(c, Vector2.ZERO).grow(NEAR)):
		var way := net.sway[s]
		var like: float = STROLL.get(net.kind[way], 0.0)
		if like <= 0.0 or net.has_flag(s, Streets.TUNNEL) or net.kind[way] < 14 and maxi(net.walk_r[way], net.walk_l[way]) < 12: continue
		var a := net.flat(net.sa[s])
		if a.distance_to(c) > NEAR: continue
		var b := net.flat(net.sb[s])
		var middle := (a + b) / 2.0
		var much := busy(middle)
		for k in range(4, life._way.size(), 5):                   # most of them where the rider will pass
			if Vector2(life._way[k].x, life._way[k].z).distance_squared_to(middle) < 900.0:
				like *= 2.4
				break
		sum += like * a.distance_to(b) * (0.45 + 0.30 * much) * (1.0 + 1.5 * life.river) * ((0.25 + 0.05 * much) if life.night else 1.0)
		_segs.append(s)
		_odds.append(sum)
	want = minf(sum / 40.0 * (0.6 if _rain() else 1.0) * (0.75 if _cold() > 0.8 else 1.0), WALKING - 4)
	# what stands in the way on the pavement
	_around.clear()
	var things := Things.shared()
	for i in things.inside(Rect2(c, Vector2.ZERO).grow(NEAR)):
		var at: Variant = things.spot_of(i)
		if at == null: continue
		var size := things._footprints[things.kinds[i]]
		var r := clampf((size.x + size.y) / 2.0, 0.15, 1.6) + 0.35
		var t := Vector3((at as Vector3).x, (at as Vector3).z, r)
		for x in range(floori((t.x - r) / 3.0), floori((t.x + r) / 3.0) + 1):
			for y in range(floori((t.y - r) / 3.0), floori((t.y + r) / 3.0) + 1): _around.get_or_add(Vector2i(x, y), []).append(t)


func _good_walk(s: int, _n: int, turn: float) -> float:
	var net := life.net
	var way := net.sway[s]
	if not STROLL.has(net.kind[way]) or net.has_flag(s, Streets.TUNNEL) or net.kind[way] < 14 and maxi(net.walk_r[way], net.walk_l[way]) < 12: return 0.0
	return (0.4 + float(STROLL[net.kind[way]])) * (3.3 - turn) * _rng.randf_range(0.6, 1.0)


## People keep to the edge of a path and to the pavement of a street.
func _pavement(s: int, forth: bool, side: float, spread: float) -> Array:
	var net := life.net
	var way := net.sway[s]
	var half := net.width[way] / 20.0
	if net.kind[way] == 14: return [side * maxf(half - 0.4, 0.3) * spread, 0.0]
	if net.kind[way] > 14: return [side * maxf(half - 0.35, 0.2), 0.0]
	var right := (side > 0.0) == forth
	if (net.walk_r[way] if right else net.walk_l[way]) < 12:
		right = not right
		side = -side
	var walk := (net.walk_r[way] if right else net.walk_l[way]) / 10.0
	return [side * (half + (net.park_r[way] if right else net.park_l[way]) / 10.0 + walk * lerpf(0.45, 0.8, spread)), Paving.KERB]


func _dressed(age := -1.0) -> Walker:
	var w := Walker.new()
	w.look = Folk.anybody(_rng, _cold(), _rain(), life.weather.get("lights", false), age)
	w.greets = _rng.randf() < (0.5 if w.look.child else 0.14)
	w.glance = _rng.randf_range(0.0, 0.45)
	w.phase = _rng.randf() * TAU
	if w.look.prop == Folk.Prop.UMBRELLA: w.arms = Folk.Arms.UMBRELLA
	return w


func _new_walker(least: float) -> void:
	if _segs.is_empty(): return
	var net := life.net
	var s := _segs[mini(_odds.bsearch(_rng.randf() * _odds[-1]), _segs.size() - 1)]
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var spread := _rng.randf()
	var w := _dressed(_rng.randf_range(0.12, 1.0) if _rng.randf() < 0.95 else 0.05)
	w.path = Life.Path.new(net, s, net.sa[s] if _rng.randf() < 0.5 else net.sb[s], _good_walk, func(x: int, forth: bool) -> Array: return _pavement(x, forth, side, spread), 0.8)
	w.s = _rng.randf() * w.path.cum[-1]
	w.pos = w.path.at(w.s)
	if w.pos.distance_to(life._here) < least: return
	var on := w.path.at(w.s + 0.5) - w.path.at(w.s - 0.5)
	w.turn = atan2(-on.x, -on.z)
	var kind := net.kind[net.sway[s]]
	var much := busy(Vector2(w.pos.x, w.pos.z))
	var out := kind >= 15 and (life.river > 0.4 or much < 2)      # on a path in a park or by the river
	w.full = _rng.randf_range(1.05, 1.55) * (0.72 if w.look.old else 1.0)
	var l := w.look
	var free := l.prop == Folk.Prop.NONE
	var dice := _rng.randf()
	if l.old:
		if free and dice < 0.35:
			l.prop = Folk.Prop.ROLLATOR
			w.arms = Folk.Arms.PUSH
			l.bag = Folk.Bag.NONE
			w.full = 0.75
		elif free and dice < 0.6: l.prop = Folk.Prop.STICK
	elif not l.child:
		if out and dice < 0.30 and not life.night:
			_sporty(w)
		elif free and dice < 0.36:
			l.prop = Folk.Prop.PRAM
			w.arms = Folk.Arms.PUSH
			if l.bag != Folk.Bag.RUCKSACK: l.bag = Folk.Bag.NONE
			if l.lower == Folk.Lower.LONG_DRESS: l.lower = Folk.Lower.TROUSERS
			w.full = minf(w.full, 1.25)
		elif free and dice < (0.62 if out else 0.45):
			w.arms = Folk.Arms.LEAD
			w.dog = _rng.randi() % 6
			if l.bag in [Folk.Bag.SHOPPING, Folk.Bag.TWO, Folk.Bag.TOTE]: l.bag = Folk.Bag.NONE
		elif free and dice < 0.53 and much > 3:
			l.bag = Folk.Bag.SUITCASE
			w.arms = Folk.Arms.PARENT
			w.arms = Folk.Arms.CARRY
		elif free and dice < 0.60:
			l.prop = Folk.Prop.PHONE
			w.arms = Folk.Arms.PHONE
		elif free and dice < 0.66 and _cold() < 0.3 and not life.night:
			l.prop = Folk.Prop.ICE
			w.arms = Folk.Arms.TABLE
		elif free and dice < 0.72: w.arms = Folk.Arms.POCKETS
	_add(w)
	if w.legs == Folk.Legs.JOG:
		if _rng.randf() < 0.25: _sporty(_beside(w, _rng.randf_range(0.2, 0.8), 0.95))
		return
	if l.child or w.arms != Folk.Arms.SWING or l.prop != Folk.Prop.NONE:
		if l.prop == Folk.Prop.PRAM and _rng.randf() < 0.4: _beside(w, _rng.randf_range(0.2, 0.8), 0.95)
		return
	dice = _rng.randf()
	var narrow := kind < 14 and net.walk_r[net.sway[s]] < 18
	if dice < 0.14 and l.bag != Folk.Bag.TWO:                      # with a child by the hand
		var c := _beside(w, 0.05, 0.62)
		w.arms = Folk.Arms.PARENT
		c.arms = Folk.Arms.CHILD
		w.full = 0.95
		if _rng.randf() < 0.25 and not _rain():
			c.look.prop = Folk.Prop.BALLOON
			c.packed = c.look.packed()
	elif dice < 0.42:                                              # two who chat
		var o := _beside(w, clampf(_rng.randf(), 0.14, 0.95), 0.0 if narrow else 0.78, 1.0 if narrow else 0.0)
		w.glance = 0.7
		o.glance = 0.7
		w.full = minf(w.full, 1.2)
		if _rng.randf() < 0.5 and o.arms == Folk.Arms.SWING: o.arms = Folk.Arms.TALK
	w.packed = l.packed()


func _sporty(w: Walker) -> void:
	var l := w.look
	w.legs = Folk.Legs.JOG
	w.arms = Folk.Arms.JOG
	w.full = _rng.randf_range(2.5, 3.3)
	l.bag = Folk.Bag.NONE
	l.prop = Folk.Prop.NONE
	l.old = false
	l.wide = minf(l.wide, 1.08)
	l.lower = Folk.Lower.SHORTS if _cold() < 0.6 else Folk.Lower.TROUSERS
	l.flags = (l.flags & ~Folk.SCARF) | (Folk.BARE if _cold() < 0.6 else 0)
	if l.hat in [Folk.Hat.SUNHAT, Folk.Hat.FLATCAP, Folk.Hat.HOOD]: l.hat = Folk.Hat.CAP
	if l.hair == Folk.Hair.LONG: l.hair = Folk.Hair.PONYTAIL
	w.packed = l.packed()


func _beside(w: Walker, age: float, gap: float, behind := 0.0) -> Walker:
	var o := _dressed(age)
	o.with = w
	o.beside = gap
	o.behind = behind
	o.pace = w.pace
	o.full = w.full
	o.turn = w.turn
	o.pos = w.pos + Basis(Vector3.UP, w.turn) * Vector3(gap, 0, behind)
	_add(o)
	return o


func _add(w: Walker) -> void:
	w.pace = w.full if w.path else w.pace
	w.packed = w.look.packed()
	w.now = w.arms
	w.ease = 1.0
	if people.size() >= WALKING + STILL: return
	people.append(w)
	if w.path or w.with: walking += 1
	else: still += 1


# --- those who stay

const LIKES := {      # summer day, night, rain, cold: how often a seat is taken
	"cafe_parasol": [0.50, 0.42, 0.20, 0.05], "cafe_table": [0.42, 0.30, 0.0, 0.05], "bar_table": [0.45, 0.65, 0.12, 0.40], "bench": [0.30, 0.05, 0.0, 0.07], "picnic_table": [0.30, 0.04, 0.0, 0.02],
	"shelter": [0.22, 0.10, 0.35, 0.22], "tram_shelter": [0.30, 0.16, 0.42, 0.30], "bus_pole": [0.18, 0.06, 0.12, 0.18], "tram_pole": [0.30, 0.14, 0.22, 0.30],
	"market_stall": [0.60, 0.0, 0.35, 0.45], "kiosk_front": [0.55, 0.45, 0.35, 0.40], "fruit_stand": [0.40, 0.0, 0.2, 0.25], "flower_stand": [0.35, 0.0, 0.2, 0.25]}

## Fills the seats around, always with the same places taken, and forgets who is out of sight.
func _sit_down() -> void:
	if life.loaded.is_empty(): return
	var c := Vector2(life._here.x, life._here.z)
	var things := Things.shared()
	var when := 3 if _cold() > 0.6 else 2 if _rain() else 1 if life.night else 0
	var made := 0
	for i in things.inside(Rect2(c, Vector2.ZERO).grow(SEEN)):
		if still >= STILL or made > 11: break
		var what: String = Furniture.KINDS[things.kinds[i]]
		if not LIKES.has(what): continue
		var spot: Variant = things.spot_of(i)
		if spot == null: continue
		var at: Vector3 = spot
		if Vector2(at.x, at.z).distance_to(c) > SEEN: continue
		var often: float = LIKES[what][when]
		if when == 1 and busy(Vector2(at.x, at.z)) < 4: often *= 0.35
		var seats: Array = Goods.SEATS.get(what, []) + Goods.STANDS.get(what, [])
		for k in seats.size():
			var id := i * 8 + k
			if _taken.has(id) or (hash([id, _luck]) % 1000) / 1000.0 > often: continue
			var turn := Basis(Vector3.UP, things.spots[i * 3 + 2])
			var p: Array = seats[k]
			var sits: bool = p[1] > 0.1
			var w := _dressed(0.05 if sits and _rng.randf() < 0.1 else -1.0 if _rng.randf() < 0.5 else 0.5)
			w.place = id
			w.pos = at + turn * Vector3(p[0], 0.0, p[2])
			if life._off_way(w.pos) < 1.3: continue
			w.turn = things.spots[i * 3 + 2] + float(p[3]) + PI
			w.way = w.turn
			_busy_hands(w, what, sits)
			if sits: w.pos.y += float(p[1]) - 0.465 * w.look.tall
			w.home = w.pos
			_taken[id] = true
			_add(w)
			made += 1
	if c.distance_to(STAIRS) < SEEN + 20.0: _sit_on_stairs(c, when)
	if when == 0 and still < STILL - 6: _lie_down(c)
	if still < STILL - 6: _chat(c)


const STAIRS := Vector2(1440.0, 1403.0)     # the great stairs at the Burgplatz

## On the stairs one sits in twos and threes and looks at the Rhine.
func _sit_on_stairs(c: Vector2, when: int) -> void:
	var seats := Landmarks.stair_seats()
	var often: float = [0.24, 0.13, 0.0, 0.02][when]
	var made := 0
	for i in seats.size():
		if still >= STILL - 12 or made > 7: return
		var id := (1 << 40) + i
		if _taken.has(id) or (hash([i / 3, _luck, 5]) % 1000) / 1000.0 > often or hash([i, _luck]) % 5 == 0: continue
		var p := seats[i]
		if Vector2(p.x, p.z).distance_to(c) > SEEN or life._off_way(p) < 1.3: continue
		var w := _dressed(_rng.randf_range(0.14, 0.8))
		w.place = id
		_busy_hands(w, "stairs", true)
		if w.arms == Folk.Arms.LAP and _rng.randf() < 0.4: w.arms = Folk.Arms.TALK
		w.pos = p - Vector3(0, 0.465 * w.look.tall, 0)
		w.home = w.pos
		w.turn = PI / 2.0
		w.way = w.turn
		w.glance = _rng.randf_range(-0.5, 0.5)
		_taken[id] = true
		_add(w)
		made += 1


func _busy_hands(w: Walker, what: String, sits: bool) -> void:
	var l := w.look
	l.bag = l.bag if not sits and l.bag != Folk.Bag.TWO else Folk.Bag.NONE
	w.swing = 0.0
	if sits:
		w.legs = Folk.Legs.SIT
		w.arms = Folk.Arms.LAP
		l.old = false                                # sits upright
		if l.lower == Folk.Lower.COAT: l.lower = Folk.Lower.JACKET
		l.prop = Folk.Prop.NONE
		if what.begins_with("cafe") or what == "picnic_table":
			if _rng.randf() < 0.55:
				w.arms = Folk.Arms.TABLE
				l.prop = Folk.Prop.CUP if _rng.randf() < 0.5 or l.child else Folk.Prop.BEER
			else: w.arms = Folk.Arms.TALK
		elif _rng.randf() < 0.35:
			w.arms = Folk.Arms.PHONE
			l.prop = Folk.Prop.PHONE
		elif _rng.randf() < 0.25: l.prop = Folk.Prop.BOOK
		return
	if l.prop == Folk.Prop.UMBRELLA:
		if not "shelter" in what: return
		l.prop = Folk.Prop.NONE
		w.arms = Folk.Arms.SWING
	if what == "bar_table":
		l.prop = Folk.Prop.BEER
		w.arms = Folk.Arms.TABLE
	elif "pole" in what or "shelter" in what:
		w.arms = [Folk.Arms.PHONE, Folk.Arms.POCKETS, Folk.Arms.FOLDED, Folk.Arms.SWING, Folk.Arms.BACK][_rng.randi() % 5]
		if w.arms == Folk.Arms.PHONE: l.prop = Folk.Prop.PHONE
	else: w.arms = [Folk.Arms.TALK, Folk.Arms.SWING, Folk.Arms.BACK, Folk.Arms.TALK][_rng.randi() % 4]


## Two or three who stand together on a square or in a pedestrian street.
func _chat(c: Vector2) -> void:
	var net := life.net
	for go in 4:                                                   # out on a square
		var q := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(35.0, SEEN)
		if busy(q) < 3 or _rng.randf() > 0.10 + 0.07 * busy(q) or _around.has(Vector2i((q / 3.0).floor())): continue
		var y := ground(q)
		if not is_finite(y) or net.room(q) < 1.6 or indoors(q) or not _paved(q): continue
		if absf(ground(q + Vector2(2, 0)) - y) > 0.25 or absf(ground(q + Vector2(0, 2)) - y) > 0.25 or life._off_way(Vector3(q.x, y, q.y)) < 2.4: continue
		var id := -2 - (floori(q.x / 9.0) * 4096 + floori(q.y / 9.0) & 0xffffff)
		if _taken.has(id): continue
		_taken[id] = true
		_ring(Vector3(q.x, y, q.y), 1 + int(_rng.randf() < 0.8) + int(_rng.randf() < 0.35) + int(_rng.randf() < 0.2), 0.5, id, false)
		break
	for go in 3:
		if _segs.is_empty(): return
		var k := _rng.randi() % _segs.size()
		var s := _segs[k]
		var way := net.sway[s]
		if net.kind[way] != 14 and net.kind[way] != 17: continue
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		var p := a.lerp(b, _rng.randf())
		var flat := Vector2(p.x, p.z)
		var much := busy(flat)
		if much < 2 and life.river < 0.5 or _rng.randf() > 0.12 + 0.08 * much: continue
		if net.has_flag(s, Streets.BRIDGE) or flat.distance_to(c) > SEEN or flat.distance_to(c) < 45.0 and not _taken.is_empty(): continue
		var side := net.flat(net.sb[s]).direction_to(net.flat(net.sa[s])).orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
		flat += side * (net.width[way] / 20.0 + (0.9 if net.kind[way] == 17 else -0.8))
		var y := ground(flat)
		if not is_finite(y) or absf(y - p.y) > 0.6: continue
		if _around.has(Vector2i((flat / 3.0).floor())) or life._off_way(Vector3(flat.x, p.y, flat.y)) < 2.4: continue
		if indoors(flat): continue
		var id := -2 - (floori(flat.x / 12.0) * 4096 + floori(flat.y / 12.0) & 0xffffff)
		if _taken.has(id): continue
		_taken[id] = true
		_ring(Vector3(flat.x, maxf(p.y, y) if net.kind[way] == 14 else y, flat.y), 2 + int(_rng.randf() < 0.4) + int(_rng.randf() < 0.2), 0.48, id, false)
		return


## On a summer day by the river and in parks: some sit in the grass.
func _lie_down(c: Vector2) -> void:
	for go in 2:
		var p := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(45.0, SEEN)
		if (life.river < 0.35 and busy(p) < 1) or not meadow(p, 1.6): continue
		var id := -2 - (floori(p.x / 14.0) * 4096 + floori(p.y / 14.0) & 0xffffff)
		if _taken.has(id): continue
		_taken[id] = true
		_ring(Vector3(p.x, ground(p), p.y), 1 + _rng.randi() % 4, 0.75, id, true)
		return


func _ring(p: Vector3, many: int, r: float, id: int, low: bool) -> void:
	var from := _rng.randf() * TAU
	for k in many:
		var w := _dressed(0.05 if low and many > 2 and k == 2 else _rng.randf_range(0.14, 0.8 if low else 1.0))
		var a := from + k * TAU / many + _rng.randf_range(-0.2, 0.2)
		w.pos = p + Vector3(sin(a), 0, cos(a)) * r
		w.home = w.pos
		w.turn = a                        # they look at the middle
		w.way = a
		w.place = id
		w.swing = 0.0
		w.glance = 0.5
		var l := w.look
		if low:
			w.legs = Folk.Legs.GRASS
			l.bag = Folk.Bag.NONE
			l.old = false
			if l.lower in [Folk.Lower.LONG_DRESS, Folk.Lower.DRESS, Folk.Lower.SKIRT]: l.lower = Folk.Lower.SHORTS
			w.pos.y = ground(Vector2(w.pos.x, w.pos.z))
			w.arms = [Folk.Arms.TALK, Folk.Arms.LAP, Folk.Arms.TABLE][_rng.randi() % 3]
			if w.arms == Folk.Arms.TABLE: l.prop = Folk.Prop.BEER if not l.child else Folk.Prop.ICE
			if many == 1:
				w.arms = Folk.Arms.LAP
				l.prop = Folk.Prop.BOOK
		elif l.prop != Folk.Prop.UMBRELLA:
			w.arms = [Folk.Arms.TALK, Folk.Arms.TALK, Folk.Arms.FOLDED, Folk.Arms.POCKETS, Folk.Arms.SWING][_rng.randi() % 5]
		_add(w)

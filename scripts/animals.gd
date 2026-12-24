class_name Animals extends Node3D
## Animals around the rider: geese, ducks, swans and a heron by the water, cows, sheep and horses on the meadows, rabbits at dusk, cats on street
## cabinets, pigeons that fly up, gulls over the Rhine, the green parakeets of the Königsallee and the parks, and dogs on the lead.
## Where they live stands in city/map/life.json (tools/build_life.py); what they look like in Fauna. A child of Life like Crowd.

const FAR := {"cow": 260.0, "horse": 240.0, "sheep": 230.0, "swan": 220.0, "goose": 170.0, "nile_goose": 170.0, "heron": 170.0, "duck": 130.0, "parakeet": 230.0, "rabbit": 90.0, "pigeon": 120.0}
const SPACE := {"cow": 3.0, "horse": 3.0, "sheep": 1.6, "swan": 1.8, "goose": 1.1, "nile_goose": 1.0, "duck": 0.9, "rabbit": 1.0, "pigeon": 0.35}
const PACE := {"cow": 0.7, "horse": 0.9, "sheep": 0.6, "swan": 0.35, "goose": 0.5, "nile_goose": 0.5, "heron": 0.4, "duck": 0.3, "rabbit": 2.2, "pigeon": 0.45, "cat": 0.0}
const MOST := {"pigeon": 60, "gull": 22, "parakeet": 32, "duck": 40, "goose": 50, "nile_goose": 20, "swan": 24, "heron": 6, "rabbit": 36, "cow": 36, "sheep": 50, "horse": 16, "dog": 16, "cat": 8}
const SHY := 8.0                        # metres at which pigeons and rabbits are off
enum Does {FEEDS, SWIMS, FLIES, GLIDES}


class Beast:
	var what := ""
	var herd := -1
	var pos := Vector3.ZERO
	var goal := Vector3.ZERO
	var turn := 0.0
	var does := 0
	var phase := 0.0
	var step := 0.0
	var feeds := 1.0
	var size := 1.0
	var look := Color.BLACK
	var wait := 0.0
	var pace := 0.0
	var from := Vector3.ZERO            # a flight from here to goal
	var fly := 0.0                      # 0 ... 1 of it
	var long := 1.0                     # seconds
	var high := 6.0
	var bend := 0.0
	var tilt := 0.0
	var gone := false


var life: Life
var beasts: Array[Beast] = []
var _herds: Array = []                  # [animal, x, z, radius, how many, level of the water]
var _grid := {}                         # cell of 256 m -> numbers
var _out := {}                          # herds that are out
var _tried := {}                        # and those that found no place: try again later
var _drawn := {}                        # animal -> [node, shadow]
var _gulls: Array[Beast] = []
var _flocks := {}                       # herd of parakeets -> seconds to the next flight, or below 0 in the air
var _cats := {}
var _wait := 0.0
var _rng := RandomNumberGenerator.new()
var _lead: MultiMeshInstance3D


func _init(owner_life: Life) -> void:
	life = owner_life
	_rng.seed = life._rng.randi()


func clear() -> void:
	beasts.clear()
	_out.clear()
	_tried.clear()
	_gulls.clear()
	_flocks.clear()
	_cats.clear()
	_wait = 0.0
	for what: String in _drawn: _show(what, 0)
	if _lead: _lead.multimesh.visible_instance_count = 0


func _show(what: String, count: int) -> void:
	for n: MultiMeshInstance3D in _drawn[what]:
		n.multimesh.visible_instance_count = count
		n.visible = count > 0


func _nodes(what: String) -> Array:
	if not _drawn.has(what):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Fauna.figure(what)
		mm.instance_count = MOST[what]
		var list := []
		for k in 2:
			if k == 1 and what in ["parakeet", "gull", "duck"]: break           # too small or too high for a shadow
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = Fauna.paint(what)[k]
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if k == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.custom_aabb = AABB(Vector3(-300, -60, -300), Vector3(600, 160, 600))
			add_child(n)
			list.append(n)
		_drawn[what] = list
	return _drawn[what]


func update(dt: float) -> void:
	var eye := Vector2(life._here.x, life._here.z)
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.8
		_look_around(eye)
	_fly_gulls(dt)
	var scared := false
	var count := {}
	for i in range(beasts.size() - 1, -1, -1):
		var b := beasts[i]
		if b.gone:
			beasts.remove_at(i)
			continue
		if b.what == "gull": pass
		elif b.does == Does.FLIES: _flight(b, dt)
		else:
			var gap := Vector2(b.pos.x, b.pos.z).distance_to(eye)
			if gap < SHY and b.what in ["pigeon", "rabbit"] and absf(b.pos.y - life._here.y) < 4.0:
				if b.what == "pigeon":
					_take_off(b, eye)
					scared = true
				else: _hop_away(b, eye)
			_potter(b, dt, gap)
		_put(b, count)
	if scared and life.sound:
		for b in beasts:                       # one flies, all fly
			if b.what == "pigeon" and b.does != Does.FLIES and Vector2(b.pos.x, b.pos.z).distance_to(eye) < SHY + 7.0: _take_off(b, eye)
		life.sound.play("flutter", 0.35, _rng.randf_range(0.92, 1.08))
	_walk_dogs(count)
	for what: String in _drawn: _show(what, count.get(what, 0))
	position = life._here


func _put(b: Beast, count: Dictionary) -> void:
	var k: int = count.get(b.what, 0)
	if k >= MOST[b.what]: return
	count[b.what] = k + 1
	var mm: MultiMesh = (_nodes(b.what)[0] as MultiMeshInstance3D).multimesh
	mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, b.turn) * Basis(Vector3.BACK, b.tilt) * Basis.from_scale(Vector3.ONE * b.size), b.pos - life._here))
	mm.set_instance_color(k, b.look)
	mm.set_instance_custom_data(k, Color(b.phase, b.does, b.step, b.feeds))


# --- who is there

func _load() -> void:
	_herds = Things.shared().life.get("herds", [])
	for i in _herds.size(): _grid.get_or_add(Vector2i(floori(_herds[i][1] / 256.0), floori(_herds[i][2] / 256.0)), []).append(i)


func _look_around(eye: Vector2) -> void:
	if _grid.is_empty(): _load()
	var snow: bool = life.weather.get("snow", 0.0) > 0.3
	for id: int in _out.keys():
		var h: Array = _herds[id]
		if Vector2(h[1], h[2]).distance_to(eye) > FAR[_kind(h[0])] + 40.0:
			_out.erase(id)
			_flocks.erase(id)
			for b in beasts:
				if b.herd == id: b.gone = true
	var cell := Vector2i((eye / 256.0).floor())
	var made := 0
	for x in range(-2, 3):
		for y in range(-2, 3):
			for id: int in _grid.get(cell + Vector2i(x, y), []):
				if _out.has(id) or made > 2 or _tried.get(id, 0.0) > life._clock: continue
				var h: Array = _herds[id]
				var what := _kind(h[0])
				if Vector2(h[1], h[2]).distance_to(eye) > FAR[what]: continue
				if what == "rabbit" and (life.dim < 0.12 or snow) or snow and what in ["cow", "sheep", "horse"] or what in ["pigeon", "parakeet"] and life.dim > 0.7: continue
				made += 1
				if what == "parakeet":
					_out[id] = true
					_flocks[id] = _rng.randf_range(1.0, 7.0)
				elif _settle(id, h, what): _out[id] = true
				else: _tried[id] = life._clock + 6.0
	for id: int in _flocks:
		_flocks[id] -= 0.8
		if _flocks[id] < 0.0:
			_flocks[id] = _rng.randf_range(16.0, 32.0)
			_flock(id)
	_seat_cats(eye)


static func _kind(name_there: String) -> String: return "goose" if name_there == "goose_swims" else name_there


## Puts a herd on its place. False where no ground is loaded yet or nobody finds room.
func _settle(id: int, h: Array, what: String) -> bool:
	var swims := h.size() > 5
	var middle := Vector2(h[1], h[2])
	if not is_finite(life.crowd.ground(middle)): return false
	var spots := PackedVector2Array()
	for k in int(h[4]):
		for go in 5:
			var p := middle + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(h[3])
			var free := true
			for q in spots:
				if q.distance_to(p) < SPACE.get(what, 1.0): free = false
			if not free or not swims and not _good(what, p): continue
			spots.append(p)
			var b := Beast.new()
			b.what = what
			b.herd = id
			b.does = Does.SWIMS if swims else Does.FEEDS
			b.pos = Vector3(p.x, float(h[5]) if swims else life.crowd.ground(p), p.y)
			b.goal = b.pos
			b.turn = _rng.randf() * TAU
			b.phase = _rng.randf() * TAU
			b.wait = _rng.randf_range(1.0, 14.0)
			b.size = _rng.randf_range(0.92, 1.08)
			b.feeds = 0.0 if what == "heron" or swims and what != "duck" and _rng.randf() < 0.6 else 1.0
			b.look = Color(_rng.randi() % 3 if what != "duck" else _rng.randi() % 2, _rng.randf_range(0.0, 6.0), 0)
			beasts.append(b)
			break
	return not spots.is_empty()


func _good(what: String, p: Vector2) -> bool:
	if what == "pigeon": return is_finite(life.crowd.ground(p)) and not life.crowd.indoors(p) and not life.crowd._around.has(Vector2i((p / 3.0).floor()))
	return life.crowd.meadow(p, 0.8 if what in ["cow", "horse"] else 0.4)


# --- on the ground and on the water

func _potter(b: Beast, dt: float, gap: float) -> void:
	b.wait -= dt
	if b.wait < 0.0 and PACE[b.what] > 0.0:
		b.wait = _rng.randf_range(5.0, 18.0) if b.does == Does.FEEDS else _rng.randf_range(6.0, 12.0)
		var h: Array = _herds[b.herd]
		var p := Vector2(h[1], h[2]) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * float(h[3])
		p = Vector2(b.pos.x, b.pos.z) + (p - Vector2(b.pos.x, b.pos.z)).limit_length(5.0)
		if b.does == Does.SWIMS: b.goal = Vector3(p.x, b.pos.y, p.y)
		elif gap < 120.0 and _good(b.what, p): b.goal = Vector3(p.x, life.crowd.ground(p), p.y)
		b.pace = PACE[b.what]
	var way := Vector2(b.goal.x - b.pos.x, b.goal.z - b.pos.z)
	if way.length() < 0.08:
		b.step = move_toward(b.step, 0.0, dt * 3.0)
		return
	var turn := wrapf(atan2(-way.x, -way.y) - b.turn, -PI, PI)
	b.turn += clampf(turn, -dt * 2.2, dt * 2.2)
	if absf(turn) > 1.2: return
	var on := Vector2.from_angle(-b.turn - PI / 2.0) * minf(b.pace * dt, way.length())
	b.pos.x += on.x
	b.pos.z += on.y
	if b.does == Does.FEEDS:
		b.pos.y = lerpf(b.pos.y, life.crowd.ground(Vector2(b.pos.x, b.pos.z)), 1.0 - exp(-dt * 9.0))
		b.step = move_toward(b.step, 1.0, dt * 3.0)
		b.phase = fmod(b.phase + on.length() / float(Fauna.KINDS[b.what].step) / b.size * PI, TAU)
		if b.what == "rabbit": b.pos.y += absf(sin(b.phase)) * 0.05


func _hop_away(b: Beast, eye: Vector2) -> void:
	if b.pace > 3.0 and Vector2(b.goal.x - b.pos.x, b.goal.z - b.pos.z).length() > 0.5: return
	var p := Vector2(b.pos.x, b.pos.z)
	var to := p + (p - eye).normalized().rotated(_rng.randf_range(-0.6, 0.6)) * 9.0
	if not is_finite(life.crowd.ground(to)) or life.crowd.indoors(to): return
	b.goal = Vector3(to.x, life.crowd.ground(to), to.y)
	b.pace = 5.0
	b.wait = 8.0


# --- in the air

func _take_off(b: Beast, eye: Vector2) -> void:
	b.from = b.pos
	b.does = Does.FLIES
	b.fly = -_rng.randf() * 0.10
	b.high = _rng.randf_range(4.0, 8.0)
	b.long = _rng.randf_range(4.5, 6.5)
	b.bend = _rng.randf_range(6.0, 13.0) * (1.0 if b.herd % 2 else -1.0)
	b.goal = Vector3.INF
	for go in 6:                                   # lands on the square again, well beside the rider
		var p := Vector2(b.pos.x, b.pos.z) + ((Vector2(b.pos.x, b.pos.z) - eye).normalized().rotated(_rng.randf_range(-1.2, 1.2))) * _rng.randf_range(12.0, 22.0)
		if _good("pigeon", p) and life._off_way(Vector3(p.x, b.pos.y, p.y)) > 5.0:
			b.goal = Vector3(p.x, life.crowd.ground(p), p.y)
			break
	if b.goal == Vector3.INF:                      # or up over the roofs
		b.goal = b.pos + Vector3(_rng.randf_range(-40, 40), 26.0, _rng.randf_range(-40, 40))
		b.high = 4.0


func _flight(b: Beast, dt: float) -> void:
	b.fly += dt / b.long
	if b.fly < 0.0: return
	var last := b.pos
	var s := minf(b.fly, 1.0)
	var soft := s * s * (3.0 - 2.0 * s) * 0.5 + s * 0.5
	var across := Vector3(-(b.goal.z - b.from.z), 0, b.goal.x - b.from.x).normalized()
	b.pos = b.from.lerp(b.goal, soft) + across * sin(s * PI) * b.bend + Vector3.UP * pow(sin(s * PI), 0.7) * b.high
	var went := b.pos - last
	if Vector2(went.x, went.z).length() > 0.001:
		var turn := wrapf(atan2(-went.x, -went.z) - b.turn, -PI, PI)
		b.turn += turn * (1.0 - exp(-dt * 6.0))
		b.tilt = lerpf(b.tilt, clampf(turn * 2.0, -0.6, 0.6), 1.0 - exp(-dt * 4.0))
	if b.fly >= 1.0:
		b.tilt = 0.0
		if b.what == "parakeet" or b.goal.y > life._here.y + 15.0:
			b.gone = true
			return
		b.does = Does.FEEDS
		b.goal = b.pos
		b.wait = _rng.randf_range(4.0, 12.0)


## The parakeets rush from tree to tree, all together and with much noise.
func _flock(id: int) -> void:
	var h: Array = _herds[id]
	var middle := Vector2(h[1], h[2])
	var y: float = life.crowd.ground(middle)
	if not is_finite(y): return
	var a := middle + Vector2.from_angle(_rng.randf() * TAU) * float(h[3]) * 1.3
	var b := middle * 2.0 - a + Vector2(_rng.randf_range(-15, 15), _rng.randf_range(-15, 15))
	var long := a.distance_to(b) / 11.0
	var bend := _rng.randf_range(-22.0, 22.0)
	for k in int(h[4]):
		var p := Beast.new()
		p.what = "parakeet"
		p.herd = id
		p.does = Does.FLIES
		var off := Vector3(_rng.randf_range(-4, 4), _rng.randf_range(-1.6, 1.6), _rng.randf_range(-4, 4))
		p.from = Vector3(a.x, y + 9.0, a.y) + off
		p.goal = Vector3(b.x, y + 9.0, b.y) + off
		p.pos = p.from
		p.bend = bend
		p.high = 4.5
		p.long = long
		p.fly = -k * 0.018 - _rng.randf() * 0.05
		p.turn = atan2(a.x - b.x, a.y - b.y)
		p.phase = _rng.randf() * TAU
		p.size = _rng.randf_range(0.95, 1.1)
		beasts.append(p)
	if life.sound and Vector2(life._here.x, life._here.z).distance_to(middle) < 120.0: life.sound.play("parakeets", 0.30, _rng.randf_range(0.95, 1.06))


## Some gulls sail over the river, best behind a ship.
func _fly_gulls(dt: float) -> void:
	var many := 0 if life.river < 0.08 or life.dim > 0.8 or life.stream.is_empty() else 12
	while _gulls.size() > many: (_gulls.pop_back() as Beast).gone = true
	if many == 0: return
	var near: Node3D = null
	var best := 420.0
	for k: int in life.ships:
		var s: Node3D = life.ships[k]
		if s.position.distance_to(life._here) < best:
			best = s.position.distance_to(life._here)
			near = s
	var water := life.stream[0]
	for p in life.stream:
		if p.distance_squared_to(life._here) < water.distance_squared_to(life._here): water = p
	while _gulls.size() < many:
		var b := Beast.new()
		b.what = "gull"
		b.does = Does.GLIDES
		b.phase = _rng.randf() * TAU
		b.wait = _rng.randf_range(0.0, 1.0)
		b.high = _rng.randf_range(4.0, 17.0)
		b.bend = _rng.randf_range(9.0, 34.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		b.size = _rng.randf_range(0.95, 1.15)
		b.goal = Vector3.INF
		_gulls.append(b)
		beasts.append(b)
	for k in _gulls.size():
		var b := _gulls[k]
		var middle := near.position + near.basis.z * -30.0 if near and k % 3 != 2 else water.lerp(life._here, 0.62 + 0.03 * k) + Vector3(18.0 * sin(k * 2.4), 0, 18.0 * cos(k * 2.4))
		middle.y = water.y + (0.0 if near and k % 3 != 2 else 6.0)
		if b.goal == Vector3.INF or b.goal.distance_to(middle) > 700.0: b.goal = middle
		b.goal = b.goal.lerp(middle, 1.0 - exp(-dt * 0.35))
		var speed := 8.5 / absf(b.bend)
		b.phase = fmod(b.phase + dt * speed, TAU)
		var a := b.phase * signf(b.bend)
		var r := absf(b.bend)
		b.pos = b.goal + Vector3(cos(a) * r, b.high + 1.6 * sin(b.phase * 2.0 + k), sin(a) * r * 1.35)
		var ahead := Vector3(-sin(a), 0, cos(a) * 1.35) * signf(b.bend)
		b.turn = atan2(-ahead.x, -ahead.z)
		b.tilt = 0.42 * signf(b.bend) * -1.0


# --- with people

func _seat_cats(eye: Vector2) -> void:
	for id: int in _cats.keys():
		if (_cats[id] as Beast).pos.distance_to(life._here) > 110.0:
			(_cats[id] as Beast).gone = true
			_cats.erase(id)
	if life.weather.get("wet", 0.0) > 0.5 or life.weather.get("snow", 0.0) > 0.3: return
	var things := Things.shared()
	for i in things.inside(Rect2(eye, Vector2.ZERO).grow(90.0)):
		if things.kinds[i] != 18 or _cats.has(i) or hash(i * 7 + 3) % 100 > 6 or _cats.size() >= MOST.cat: continue
		var at: Variant = things.spot_of(i)
		if at == null or life.crowd.busy(things.place(i)) > 4: continue
		var b := Beast.new()
		b.what = "cat"
		b.pos = at + Vector3.UP * Furniture.mesh(18).get_aabb().end.y
		b.turn = things.spots[i * 3 + 2] + PI
		b.phase = _rng.randf() * TAU
		b.look = Color(hash(i) % 3, 0, 0)
		b.feeds = 0.0
		b.goal = b.pos
		_cats[i] = b
		beasts.append(b)


func _walk_dogs(count: Dictionary) -> void:
	var k := 0
	for w in life.crowd.dogs:
		if k >= MOST.dog: break
		var mm: MultiMesh = (_nodes("dog")[0] as MultiMeshInstance3D).multimesh
		var size: float = [1.0, 0.62, 1.15, 0.8, 0.7, 1.05][w.dog]
		var sway := 0.12 * sin(life._clock * 0.9 + w.dog * 2.0 + w.look.top)
		var stand := Basis(Vector3.UP, w.turn)
		var p := w.pos + stand * Vector3(0.52 + sway, 0, -0.95)
		mm.set_instance_transform(k, Transform3D(stand * Basis(Vector3.UP, sway * 1.5) * Basis.from_scale(Vector3.ONE * size), p - life._here))
		mm.set_instance_color(k, Color(w.dog % 3, w.look.top, 0))
		mm.set_instance_custom_data(k, Color(fmod(w.phase * 2.0, TAU), 0, w.swing, 0.0))
		if _lead == null:
			_lead = MultiMeshInstance3D.new()
			_lead.multimesh = MultiMesh.new()
			_lead.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			var bar := BoxMesh.new()
			bar.size = Vector3(0.012, 0.012, 1.0)
			_lead.multimesh.mesh = bar
			_lead.multimesh.instance_count = MOST.dog
			_lead.material_override = Cyclist.cel(Color("c8453a"), 0.0, 0.0)
			_lead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_lead.custom_aabb = AABB(Vector3(-300, -60, -300), Vector3(600, 160, 600))
			add_child(_lead)
		var hand := w.pos + stand * (Vector3(0.27, 0.86, -0.24) * w.look.tall)
		var neck := p + stand * Vector3(0, 0.52, -0.25) * size
		var way := neck - hand
		_lead.multimesh.set_instance_transform(k, Transform3D(Basis.looking_at(way).scaled_local(Vector3(1, 1, way.length())), (hand + neck) / 2.0 - life._here))
		k += 1
	count["dog"] = k
	if k > 0: _nodes("dog")
	if _lead: _lead.multimesh.visible_instance_count = k

class_name Secrets extends Node3D
## Small surprises hidden in the mapped city. Each has its place and its time; whoever rides close enough while it is there has found it.
## The explorer map shows how many there are and gives a hint for each. The figures: scripts/secret_models.gd.
## Children stand at city positions like those of Life; the node itself takes the floating origin away.

signal found(id: String)

## id -> name, hint, [lat, lon] (none: the river, or wherever the rider is), when, how close one has to come
const LIST := {
	"wheels": {name = "The cartwheelers of Burgplatz", hint = "On the castle square by the Rhine some people cannot keep their feet on the ground.", at = [51.226955, 6.771713], when = "day", reach = 45.0},
	"duck": {name = "The very big duck", hint = "By day something yellow swims past the Rheinpark.", at = [51.238300, 6.765300], when = "day", reach = 330.0},
	"monster": {name = "Rhenania, the lady of the river", hint = "After dark, near Kaiserswerth, it pays to watch the water.", at = [51.299500, 6.728000], when = "night", reach = 330.0},
	"ufo": {name = "Visitors at the Rheinturm", hint = "At night the tallest tower of the city is a landing light. For whom?", at = [51.217900, 6.761600], when = "night", reach = 900.0},
	"sleigh": {name = "The sleigh above the roofs", hint = "At Christmas, by night, one should look up now and then.", when = "christmas", reach = 500.0},
	"lanterns": {name = "The procession of lanterns", hint = "On an autumn night children sing in the lanes of Niederkassel.", at = [51.241283, 6.751752], when = "autumn", reach = 40.0},
	"balloon": {name = "The flying glass of beer", hint = "In fair summer weather look up from the dyke at Lörick.", at = [51.247800, 6.731500], when = "summer", reach = 420.0},
	"mammoth": {name = "The neighbour from the ice age", hint = "In the Neander valley somebody has not noticed how late it is.", at = [51.226471, 6.951344], when = "", reach = 45.0},
	"gentleman": {name = "The gentleman of 1884", hint = "In the evening sun someone on a very tall wheel rides by the Rhine in Golzheim.", at = [51.238483, 6.769780], when = "evening", reach = 30.0},
	"mustard": {name = "The laughing pot of mustard", hint = "It is as hot as it is cheerful, and it stands at the edge of the Hofgarten.", at = [51.231823, 6.774409], when = "", reach = 30.0},
	"helau": {name = "Helau!", hint = "Tell the game what people shout here at carnival, instead of a street.", when = "never", reach = 0.0},
	"gnomes": {name = "The cycling club of the garden gnomes", hint = "They stand by the road in every corner of the map. When all have been found, the club is complete.", when = "never", reach = 0.0},
}
## Where the gnomes stand: the district for the hint, and the place.
const GNOMES := [
	["Oberkassel", 51.236782, 6.759958], ["Heerdt", 51.232094, 6.721364], ["Lörick", 51.246006, 6.736495], ["Büderich", 51.253929, 6.698016],
	["Langst-Kierst", 51.298794, 6.720933], ["Lank-Latum", 51.314915, 6.678724], ["Kaiserswerth", 51.301407, 6.736150], ["Angermund", 51.332787, 6.790884],
	["Ratingen", 51.297485, 6.849440], ["Gerresheim", 51.236610, 6.862418], ["Grafenberg", 51.246857, 6.839473], ["Volmerswerth", 51.183994, 6.754195]]
const CLOSE := 700.0                    # what stands on the ground is made this close

var have := {}                          # id, or "gnome3" -> unix time; the Explorer keeps it
var height := Callable()                # city place -> level of the land there, -INF where it is not loaded
var party := 0.0                        # seconds of confetti left
var _clock := 0.0
var _there := {}                        # id -> node
var _spots := {}
var _wait := 0.0
var _here := Vector3.ZERO
var _path: Life.Path                    # of the lanterns
var _walked := 0.0
var _gap := 0.0                         # how far the gentleman is ahead
var _rain: CPUParticles3D


static func gnome(i: int) -> String: return "gnome" + str(i)


func gnomes_found() -> int:
	var n := 0
	for i in GNOMES.size(): n += int(have.has(gnome(i)))
	return n


func count() -> int:
	var n := 0
	for id: String in LIST: n += int(have.has(id))
	return n


## look and light: Weather.look and Daylight.look
static func is_time(when: String, look: Dictionary, lamps: float) -> bool:
	match when:
		"": return true
		"day": return lamps < 0.3 and look.falls != 1
		"night": return lamps > 0.8
		"evening": return lamps >= 0.3 and lamps <= 0.8 and look.falls != 1
		"christmas": return look.lights and lamps > 0.8
		"autumn": return look.autumn > 0.5 and lamps > 0.8
		"summer": return lamps < 0.6 and look.falls == 0 and look.snow < 0.1
	return false


func _spot(id: String) -> Vector2:
	if not _spots.has(id):
		var at: Array = GNOMES[id.to_int()].slice(1) if id.begins_with("gnome") and id != "gnomes" else LIST[id].at
		_spots[id] = Streets.project(at[0], at[1])
	return _spots[id]


func clear() -> void:
	for id: String in _there: (_there[id] as Node3D).queue_free()
	_there.clear()
	_path = null
	_wait = 0.0


func _drop(id: String) -> void:
	if _there.has(id): (_there[id] as Node3D).queue_free()
	_there.erase(id)


func _find(id: String) -> void:
	if have.has(id): return
	have[id] = int(Time.get_unix_time_from_system())
	found.emit(id)
	if id.begins_with("gnome") and id != "gnomes" and gnomes_found() == GNOMES.size(): _find("gnomes")


func helau() -> void:
	party = 45.0
	_find("helau")


## moving: a ride is going on. look, lamps: see is_time().
func update(dt: float, net: Streets, route: Route, d: float, moving: bool, look: Dictionary, lamps: float, life: Life) -> void:
	visible = net != null
	if net == null:
		if not _there.is_empty(): clear()
		return
	position = Vector3(-route.origin.x, 0, -route.origin.y)
	var o := Vector3(route.origin.x, 0, route.origin.y)
	_here = route.at(d) + o
	_clock += dt
	_confetti(dt)
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.5
		for id: String in LIST:
			if LIST[id].when == "never": continue
			var on := is_time(LIST[id].when, look, lamps)
			if on and LIST[id].has("at"): on = _spot(id).distance_to(Vector2(_here.x, _here.z)) < maxf(CLOSE, float(LIST[id].reach) * 3.0)
			if not on: _drop(id)
			elif not _there.has(id): _make(id, net, life)
		for i in GNOMES.size():
			var on := _spot(gnome(i)).distance_to(Vector2(_here.x, _here.z)) < 220.0
			if not on: _drop(gnome(i))
			elif not _there.has(gnome(i)): _make(gnome(i), net, life)
	for id: String in _there:
		var n: Node3D = _there[id]
		_move(id, n, dt, route, d, life)
		if not moving or not n.visible: continue
		var reach := 16.0 if id.begins_with("gnome") else float(LIST[id].reach)
		if Vector2(n.position.x - _here.x, n.position.z - _here.z).length() < reach: _find(id)


func _make(id: String, net: Streets, life: Life) -> void:
	var n := Node3D.new()
	if id.begins_with("gnome"): n = SecretModels.gnome(id.to_int())
	match id:
		"wheels":
			for i in 3:
				var c := SecretModels.cartwheeler(i)
				c.name = "child" + str(i)
				n.add_child(c)
		"duck": n = SecretModels.duck()
		"monster": n = SecretModels.monster()
		"ufo": n = SecretModels.ufo()
		"sleigh": n = SecretModels.sleigh()
		"balloon": n = SecretModels.balloon()
		"mammoth": n = SecretModels.mammoth()
		"gentleman":
			n = SecretModels.gentleman()
			_gap = 60.0
		"mustard": n = SecretModels.mustard()
		"lanterns":
			_path = _lane(net, _spot(id), life)
			_walked = 12.0
			n.add_child(SecretModels.martin())
			for i in 9: n.add_child(SecretModels.lantern_child(i))
	n.hide()
	add_child(n)
	_there[id] = n


## A street the procession can walk along.
func _lane(net: Streets, p: Vector2, life: Life) -> Life.Path:
	var best := -1
	var far := INF
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(60.0)):
		if net.sride[s] == 0 or net.kind[net.sway[s]] > 13 or net.flat(net.sa[s]).distance_to(net.flat(net.sb[s])) < 3.0: continue
		var off := p.distance_to((net.flat(net.sa[s]) + net.flat(net.sb[s])) / 2.0)
		if off < far:
			far = off
			best = s
	if best < 0: return null
	var good := func(s: int, _n: int, turn: float) -> float:
		return 0.0 if net.sride[s] == 0 or net.has_flag(s, Streets.TUNNEL) else (4.0 - turn) * (1.0 if net.kind[net.sway[s]] <= 14 else 0.3)
	return Life.Path.new(net, best, net.sa[best], good, func(s: int, forth: bool) -> Array: return life.crowd._pavement(s, forth, 1.0, 0.3), 1.0)


## On the land, towards the nearest street if `turn`.
func _stand(n: Node3D, id: String, turn := true) -> bool:
	if n.has_meta("stands"): return true
	var p := _spot(id)
	var y: float = height.call(p)
	n.visible = y > -1000.0
	if not n.visible: return false
	var net := Streets.shared()
	n.position = Vector3(p.x, Things.stand(net, p, y), p.y)
	if turn:
		var best := Vector2.INF
		for s in net.inside(Rect2(p, Vector2.ZERO).grow(40.0)):
			if net.sride[s] == 0: continue
			var q := Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s]))
			if q.distance_to(p) < best.distance_to(p): best = q
		if best != Vector2.INF: n.rotation.y = atan2(p.x - best.x, p.y - best.y) + (0.7 if id.begins_with("gnome") else 0.0)
	n.set_meta("stands", true)
	return true


## The river beside a place: [point at the water, the way it flows], `aside` metres to the right of the middle.
func _river(life: Life, p: Vector2, on: float, aside: float) -> Array:
	var near := INF
	var at := 0.0
	for i in life.stream.size():
		var off := Vector2(life.stream[i].x - p.x, life.stream[i].z - p.y).length()
		if off < near:
			near = off
			at = life._reach[i]
	var a: Vector3 = life.river_at(at + on - 30.0)[0]
	var b: Vector3 = life.river_at(at + on + 30.0)[0]
	var dir := (b - a).normalized()
	var spot := (a + b) / 2.0 + Vector3(-dir.z, 0, dir.x) * aside
	if not life.loaded.has(Vector2i((Vector2(spot.x, spot.z) / ChunkBuilder.SIZE).floor())): spot.y -= 1.2      # as for ships
	return [spot, dir]


static func _facing(z: Vector3) -> Basis:
	var flat := Vector3(-z.x, 0, -z.z).normalized()
	return Basis(Vector3.UP.cross(flat), Vector3.UP, flat)


func _move(id: String, n: Node3D, dt: float, route: Route, d: float, life: Life) -> void:
	if id.begins_with("gnome"):
		_stand(n, id)
		return
	match id:
		"mustard":
			if _stand(n, id): n.rotation.y = lerp_angle(n.rotation.y, atan2(n.position.x - _here.x, n.position.z - _here.z), 1.0 - exp(-dt * 1.2))      # it likes company
		"mammoth":
			if _stand(n, id):
				var head: Node3D = n.get_node("head")
				head.rotation = Vector3(0.10 * sin(_clock * 0.7), 0.35 * sin(_clock * 0.31), 0.0)
		"wheels":
			if not _stand(n, id): return
			for i in 3:
				var c: Node3D = n.get_child(i)
				var t := fposmod(_clock * 0.16 + i * 0.37, 2.0)            # there and back, with a rest at each end
				var go := smoothstep(0.12, 0.88, t if t < 1.0 else 2.0 - t)
				c.position = Vector3(lerpf(-4.1, 4.1, go), 0.68 + (0.05 * absf(sin(_clock * 7.0 + i)) if go == 0.0 or go == 1.0 else 0.0), (i - 1) * 2.2)
				c.rotation = Vector3(0, 0, -go * TAU * 2.0)
				var p := n.transform * Vector3(c.position.x, 0, c.position.z)         # the square is not level
				var on := Vector2(p.x, p.z)
				var low: float = height.call(on)
				if low > -1000.0: c.position.y += Things.stand(Streets.shared(), on, low) - n.position.y
		"duck":
			var at := _river(life, _spot(id), 60.0 * sin(_clock * 0.02), 88.0)
			n.position = at[0] + Vector3(0, 0.18 * sin(_clock * 0.9) - 0.3, 0)
			n.basis = _facing(at[1]) * Basis(Vector3.UP, 0.9 * sin(_clock * 0.07)) * Basis(Vector3.BACK, 0.05 * sin(_clock * 0.75))
			n.show()
		"monster":
			var turn := fposmod(_clock, 34.0)
			var up := smoothstep(0.0, 3.0, turn) * (1.0 - smoothstep(22.0, 25.0, turn))
			var at := _river(life, _spot(id), 90.0 * sin(floorf(_clock / 34.0) * 2.4) + turn * 1.6, 90.0)
			n.position = at[0] + Vector3(0, -11.0 * (1.0 - up) + 0.25 * sin(_clock * 0.8), 0)
			n.basis = _facing(at[1]) * Basis(Vector3.UP, 0.12 * sin(_clock * 0.5))
			n.visible = up > 0.02
		"ufo":
			var p := _spot(id)
			var a := _clock * 0.22
			n.position = Vector3(p.x + sin(a) * 46.0, 262.0 + 5.0 * sin(_clock * 0.6), p.y + cos(a) * 46.0)
			n.rotation = Vector3(0.10 * sin(_clock * 1.1), _clock * 0.8, 0.10 * cos(_clock * 0.9))
			n.scale = Vector3.ONE * 1.6
			for i in 12: (n.get_node("lamp" + str(i)) as Node3D).visible = posmod(i - int(_clock * 5.0), 4) != 0
			(n.get_node("beam") as Node3D).visible = fmod(_clock, 9.0) > 4.0
			n.show()
		"sleigh":
			var t := fposmod(_clock, 80.0)                    # crosses the sky ahead of the rider, then a pause
			if t < 0.1 or not n.has_meta("from"):
				var way := (route.at(minf(d + 60.0, route.length - 1.0)) - route.at(maxf(d - 5.0, 0.0))).normalized()
				var side := Vector3(-way.z, 0, way.x) * (1.0 if int(_clock / 80.0) % 2 == 0 else -1.0)
				n.set_meta("from", _here + way * 150.0 - side * 420.0)
				n.set_meta("way", (side + way * 0.25).normalized())
			var way: Vector3 = n.get_meta("way")
			n.position = (n.get_meta("from") as Vector3) + way * t * 21.0 + Vector3(0, 62.0 + 7.0 * sin(t * 0.5), 0)
			n.basis = _facing(way) * Basis(Vector3.RIGHT, 0.12 * cos(t * 0.5))
			n.scale = Vector3.ONE * 2.2
			n.visible = t < 42.0
			for i in 26: (n.get_node("spark" + str(i)) as Node3D).visible = sin(_clock * 9.0 + i * 1.9) > -0.3
		"balloon":
			var p := _spot(id)
			var a := _clock * 0.01
			n.position = Vector3(p.x + sin(a) * 160.0, 92.0 + 9.0 * sin(_clock * 0.05), p.y + cos(a * 0.8) * 110.0)
			n.rotation = Vector3(0.02 * sin(_clock * 0.4), _clock * 0.03, 0.02 * cos(_clock * 0.3))
			(n.get_node("flame") as Node3D).visible = fmod(_clock, 7.0) < 1.6
			n.show()
		"gentleman":
			# He rides ahead on the rider's own way, slower than most, and lets himself be passed.
			var near := _spot(id).distance_to(Vector2(_here.x, _here.z))
			if not n.visible and near > 260.0: _gap = 60.0
			_gap += (4.2 - life._speed) * dt
			var at := d + _gap
			n.visible = near < 330.0 and _gap > -30.0 and _gap < 160.0 and at > 6.0 and at < route.length - 6.0
			if not n.visible: return
			var side := maxf(route.half_at(at) - 0.7, 0.8)
			var o := Vector3(route.origin.x, 0, route.origin.y)
			var a := route.at(at - 1.0, side) + o
			var b := route.at(at + 1.0, side) + o
			n.position = (a + b) / 2.0
			n.basis = _facing(b - a)
			_pedal(n, _clock * 4.2 / 0.70)
		"lanterns":
			n.visible = _path != null
			if _path == null: return
			_walked += dt * 0.85
			_path.reach(_walked + 2.0)
			if _path.cum[-1] < _walked + 1.0:
				_path = _lane(_path.net, _spot(id), life)
				_walked = 12.0
				return
			n.position = _path.at(_walked)
			for i in n.get_child_count():
				var c: Node3D = n.get_child(i)
				var s := _walked - (0.0 if i == 0 else 2.4 + ((i - 1) / 2) * 1.35)
				var pose := _path.pose(maxf(s, 0.3), 0.5)
				var aside := 0.0 if i == 0 else (0.34 if i % 2 == 0 else -0.34)
				c.position = pose.origin + pose.basis.x * aside - n.position + Vector3(0, 0.02 * absf(sin(_clock * 4.5 + i)), 0)
				c.basis = pose.basis
				var step := _clock * (3.6 if i == 0 else 5.4) + i * 1.7
				for k in (4 if i == 0 else 2): (c.get_node("leg" + str(k)) as Node3D).rotation.x = (0.30 if i == 0 else 0.42) * sin(step + (PI if k in [1, 2] else 0.0))


## Both feet on the pedals of the big wheel.
static func _pedal(n: Node3D, turn: float) -> void:
	(n.get_node("big") as Node3D).rotation.x = -turn
	(n.get_node("small") as Node3D).rotation.x = -turn * 3.5
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var hip := Vector3(s * 0.09, 1.66, 0.32)
		var foot := Vector3(s * 0.13, 0.70, 0) + Basis(Vector3.RIGHT, -turn) * Vector3(0, s * 0.15, 0) + Vector3(0, 0.07, 0.03)
		var way := foot - hip
		var long := minf(way.length(), 0.915)
		var bend := sqrt(maxf(0.46 * 0.46 - long * long / 4.0, 0.0))
		var knee := hip + way / 2.0 + way.cross(Vector3.LEFT).normalized() * bend
		for part: Array in [["thigh", hip, knee], ["shin", knee, foot]]:
			var y: Vector3 = (part[1] - part[2] as Vector3).normalized()
			(n.get_node("%s%d" % [part[0], i]) as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, y, Vector3.RIGHT.cross(y)), part[1])


func _confetti(dt: float) -> void:
	party = maxf(party - dt, 0.0)
	if party > 0.0 and _rain == null:
		_rain = CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.07, 0.05)
		_rain.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_rain.material_override = m
		_rain.amount = 420
		_rain.lifetime = 5.0
		_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_rain.emission_box_extents = Vector3(9, 0.5, 9)
		_rain.direction = Vector3.DOWN
		_rain.spread = 40.0
		_rain.gravity = Vector3(0, -0.6, 0)
		_rain.initial_velocity_min = 0.6
		_rain.initial_velocity_max = 1.4
		_rain.angle_max = 360.0
		_rain.angular_velocity_min = -300.0
		_rain.angular_velocity_max = 300.0
		_rain.particle_flag_rotate_y = true
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
		g.colors = PackedColorArray([Color("e2574c"), Color("ffd23c"), Color("4fb0b8"), Color("f7f6f1"), Color("5f9d6d")])
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		_rain.color_initial_ramp = g
		_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_rain)
	if _rain:
		_rain.position = _here + Vector3(0, 6.0, 0)
		_rain.emitting = party > 5.0
		if party <= 0.0:
			_rain.queue_free()
			_rain = null

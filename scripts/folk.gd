class_name Folk extends RefCounted
## People for a MultiMesh: one mesh holds a body and everything it may wear or carry, and shaders/people.gdshaderinc hides what a person
## does not have and moves the rest. 1.72 m tall, facing -z, their right hand at +x. All of them are invented.

enum Bone {BODY, LEFT_LEG, RIGHT_LEG, LEFT_ARM, RIGHT_ARM, HEAD, SKIRT, GROUND, RIGHT_HAND, LEFT_HAND}
enum Tone {TOP, TROUSERS, SKIN, HAIR, SHOE, FOREARM, EXTRA, WHITE, INK, LIPS, SHIN, BROWN, METAL, HAT, DARK, GLASS}
enum Group {ALWAYS, HAIR, HAT, LOWER, BAG, PROP, FLAG, BUILD}
enum Hair {NONE, SHORT, LONG, BUN, PONYTAIL, BOB, CURLY, PARTED, PIGTAILS, WREATH, SPIKY}
enum Hat {NONE, CAP, BEANIE, SUNHAT, HOOD, FLATCAP, SANTA, BOBBLE}
enum Lower {TROUSERS, SKIRT, LONG_DRESS, SHORTS, COAT, JACKET, DRESS}
enum Bag {NONE, RUCKSACK, SHOULDER, SHOPPING, TWO, TOTE, SUITCASE}
enum Prop {NONE, UMBRELLA, ROLLATOR, PRAM, CUP, PHONE, BALLOON, STICK, ICE, BEER, BOOK}
enum Legs {WALK, JOG, SIT, GRASS}
enum Arms {SWING, WAVE, TALK, PUSH, UMBRELLA, PHONE, LEAD, TABLE, LAP, POCKETS, FOLDED, CARRY, JOG, BACK, PARENT, CHILD}
const BEARD := 1
const GLASSES := 2
const SCARF := 4
const BARE := 8                        # short sleeves and bare legs

const TOPS: PackedStringArray = ["f4f1e8", "d95f4c", "3f77b8", "f0c04a", "5f9d6d", "2f3a55", "d58fb4", "8fb7cf", "7a6bb0", "e2895a", "4a5160", "bcd0a0",
	"f7dfe3", "c23b4e", "2d8f8c", "f6e6b8", "9a3f5c", "6fb1d8", "e8703a", "404a7a", "c9a77a", "8a5a44", "2b2f3a", "b5485a"]
const LEGWEAR: PackedStringArray = ["2c3a5e", "3d5480", "2a2c34", "a8957a", "555b66", "cfc9bb", "6f86a8", "4a3f3a", "7a2f45", "3f5a4a", "e6e0d2", "5a4a78"]
const HAIRS: PackedStringArray = ["2a2226", "4a2c22", "7a4a2c", "b5834a", "e3c27a", "a9a9b0", "a8452c", "e8e6e4"]
const SKINS: PackedStringArray = ["f8d0b0", "f2bd98", "e4a57c", "c98558", "9a5f3e", "6b4230", "fbdcc4", "eab08c"]
const SHOES: PackedStringArray = ["2a2c34", "f0eee8", "7a4a30", "c8453a"]
const EXTRAS: PackedStringArray = ["e0503f", "2f6f9f", "f2c33d", "3f9f6d", "f5efe0", "8a5fa8", "ef8fb0", "39435c"]

static var _paint: ShaderMaterial
static var _shade: ShaderMaterial
static var _meshes := {}


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/people.gdshader")
		_paint.render_priority = -20         # before all that is really see-through
		_paint.next_pass = ShaderMaterial.new()
		_paint.next_pass.render_priority = -21
		(_paint.next_pass as ShaderMaterial).shader = preload("res://shaders/people_ink.gdshader")
		for x: Array in [["tops", TOPS], ["legwear", LEGWEAR], ["hairs", HAIRS], ["skins", SKINS], ["shoes", SHOES], ["extras", EXTRAS]]:
			var list := PackedColorArray()
			for c: String in x[1]: list.append(Color(c))
			_paint.set_shader_parameter(x[0], list)
	return _paint


static func shadow_paint() -> ShaderMaterial:
	if _shade == null:
		_shade = ShaderMaterial.new()
		_shade.shader = preload("res://shaders/people_shadow.gdshader")
	return _shade


## One person, as numbers small enough for the half floats of the instance colour.
class Look:
	var top := 0
	var legs := 0
	var hair_tone := 0
	var skin := 0
	var shoe := 0
	var extra := 0
	var hair := 1
	var hat := 0
	var lower := 0
	var bag := 0
	var prop := 0
	var flags := 0
	var woman := false
	var child := false
	var old := false
	var tall := 1.0
	var wide := 1.0

	func packed() -> Color:
		return Color(top + 32 * legs + (512 if child else 0) + (1024 if old else 0), hair_tone + 8 * skin + 64 * shoe + 256 * extra,
			hair + 16 * hat + 128 * lower + (1024 if woman else 0), bag + 8 * prop + 128 * flags)


## Who might come along. cold: 0 summer ... 1 frost; wet: it rains.
static func anybody(rng: RandomNumberGenerator, cold: float, wet: bool, festive := false, age := -1.0) -> Look:
	var w := Look.new()
	if age < 0.0: age = rng.randf()
	w.child = age < 0.12
	w.old = age > 0.84
	w.woman = rng.randf() < 0.52
	w.top = rng.randi() % TOPS.size()
	w.legs = rng.randi() % LEGWEAR.size()
	w.skin = [0, 1, 1, 7, 6, 2, 3, 4, 5, 0][rng.randi() % 10]
	w.hair_tone = [0, 0, 1, 1, 2, 2, 3, 4, 6, 5][rng.randi() % 10] if w.skin not in [3, 4, 5] else rng.randi() % 2
	if w.old: w.hair_tone = [5, 7, 5, 7, 2][rng.randi() % 5]
	w.shoe = rng.randi() % SHOES.size()
	w.extra = rng.randi() % EXTRAS.size()
	w.tall = rng.randf_range(0.60, 0.80) if w.child else rng.randf_range(0.92, 1.02) if w.woman else rng.randf_range(0.98, 1.10)
	if w.old: w.tall *= 0.96
	w.wide = rng.randf_range(0.92, 1.08) * (1.24 if rng.randf() < 0.22 and not w.child else 1.0)
	if w.woman: w.hair = [Hair.LONG, Hair.LONG, Hair.BUN, Hair.PONYTAIL, Hair.BOB, Hair.CURLY, Hair.PONYTAIL, Hair.BOB][rng.randi() % 8]
	else: w.hair = [Hair.SHORT, Hair.SHORT, Hair.PARTED, Hair.PARTED, Hair.SPIKY, Hair.CURLY, Hair.SHORT, Hair.NONE][rng.randi() % 8]
	if w.child: w.hair = Hair.PIGTAILS if w.woman and rng.randf() < 0.6 else w.hair if w.hair != Hair.NONE else Hair.SPIKY
	if w.old and not w.woman and rng.randf() < 0.55: w.hair = Hair.WREATH
	if w.old and w.woman: w.hair = Hair.BUN if rng.randf() < 0.4 else Hair.CURLY
	if not w.woman and not w.child and rng.randf() < 0.3: w.flags |= BEARD
	if rng.randf() < (0.6 if w.old else 0.2): w.flags |= GLASSES
	if cold < 0.3:                      # summer
		if rng.randf() < 0.75: w.flags |= BARE
		if w.woman: w.lower = [Lower.TROUSERS, Lower.SKIRT, Lower.DRESS, Lower.LONG_DRESS, Lower.SHORTS, Lower.TROUSERS][rng.randi() % 6]
		else: w.lower = Lower.SHORTS if rng.randf() < (0.8 if w.child else 0.35) else Lower.TROUSERS
		if rng.randf() < 0.18: w.hat = Hat.SUNHAT if w.woman or w.old else Hat.CAP
		elif w.child and rng.randf() < 0.3: w.hat = Hat.CAP
	else:
		w.lower = [Lower.JACKET, Lower.COAT, Lower.JACKET, Lower.COAT, Lower.JACKET][rng.randi() % 5] if cold > 0.55 or rng.randf() < 0.55 else Lower.TROUSERS
		if w.woman and w.lower == Lower.TROUSERS and rng.randf() < 0.3: w.lower = Lower.SKIRT
		if rng.randf() < cold * 0.75: w.flags |= SCARF
		if rng.randf() < cold * 0.8: w.hat = [Hat.BEANIE, Hat.BOBBLE, Hat.BOBBLE, Hat.BEANIE][rng.randi() % 4]
		if festive and rng.randf() < 0.10: w.hat = Hat.SANTA
	if w.old and not w.woman and w.hat == Hat.NONE and rng.randf() < 0.4: w.hat = Hat.FLATCAP
	if w.woman and w.hat == Hat.NONE and rng.randf() < 0.07: w.hat = Hat.HOOD
	if wet and w.hat == Hat.NONE and rng.randf() < 0.35: w.hat = Hat.HOOD
	if w.hat != Hat.NONE and w.hair in [Hair.BUN, Hair.CURLY, Hair.SPIKY]: w.hair = Hair.SHORT if not w.woman else Hair.BOB
	if w.hat == Hat.HOOD: w.hair = Hair.NONE
	if rng.randf() < 0.42: w.bag = [Bag.RUCKSACK, Bag.SHOULDER, Bag.SHOPPING, Bag.TOTE, Bag.RUCKSACK, Bag.TWO][rng.randi() % 6]
	if w.child: w.bag = Bag.RUCKSACK if rng.randf() < 0.4 else Bag.NONE
	if wet and rng.randf() < 0.6 and not w.child: w.prop = Prop.UMBRELLA
	return w


# --- the mesh

class Sewing:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var sides := 8
	var steps := 2
	var fine := true
	var only := Vector2.ZERO             # the group and the choices in it to which the next parts belong

	func choose(group: int, which: Array) -> void:
		var bits := 0
		for i: int in which: bits |= 1 << i
		only = Vector2(group, bits)

	func mesh(m: ArrayMesh, tone: int, bone: int, t := Transform3D()) -> void:
		var a := m.surface_get_arrays(0)
		var o := v.size()
		var flip := t.basis.determinant() < 0.0
		v.append_array(t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		for x: Vector3 in a[Mesh.ARRAY_NORMAL]: n.append((t.basis * x).normalized())
		for i in v.size() - o:
			uv.append(Vector2(tone, bone))
			uv2.append(only)
		var from: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, from.size(), 3):
			idx.append(o + from[i])
			idx.append(o + from[i + (2 if flip else 1)])
			idx.append(o + from[i + (1 if flip else 2)])

	## Rounded tube through points like Shape.loft, but with as few triangles as it takes. cap: how round the ends are, 0 flat, below 0 open.
	func loft(points: Array, radii: Array, tone: int, bone: int, cap := 0.6, round := 0, smooth := 0) -> void:
		var many := round if round > 0 and fine else sides
		var cuts := (smooth if smooth > 0 else steps) if points.size() > 2 else 1
		var spots := []                  # [middle, radii, direction]
		for k in (points.size() - 1) * cuts + 1:
			var t := float(k) / cuts
			var i := mini(int(t), points.size() - 2)
			var at: Vector3 = Shape._spline(points, t) if cuts > 1 else points[k]
			var a: Variant = radii[i]
			var b: Variant = radii[i + 1]
			var ra: Vector2 = a if a is Vector2 else Vector2(a, a)
			var rb: Vector2 = b if b is Vector2 else Vector2(b, b)
			var way: Vector3 = (points[i + 1] - points[i]) if t > i or i == 0 else (points[i + 1] - points[i - 1])
			spots.append([at, ra.lerp(rb, t - i), way.normalized()])
		if not fine: cap = 0.8 if cap >= 0.6 else -1.0
		if cap > 0.0 and fine:
			for end in 2:
				var s: Array = spots[0] if end == 0 else spots[-1]
				var r: Vector2 = s[1]
				var push: Vector3 = s[2] * (-1.0 if end == 0 else 1.0) * minf(r.x, r.y) * cap * 0.68
				var ring := [s[0] + push, r * 0.73, s[2]]
				if end == 0: spots.push_front(ring)
				else: spots.append(ring)
		var o := v.size()
		var x := Vector3.RIGHT
		for s: Array in spots:
			var way: Vector3 = s[2]
			var r: Vector2 = s[1]
			x = (x - way * x.dot(way)).normalized()
			var y := x.cross(way)
			for i in many:
				var a := i * TAU / many
				v.append(s[0] + x * cos(a) * r.x + y * sin(a) * r.y)
				n.append((x * cos(a) / maxf(r.x, 0.001) + y * sin(a) / maxf(r.y, 0.001)).normalized())
				uv.append(Vector2(tone, bone))
				uv2.append(only)
		for j in spots.size():           # lean the normals by how the tube widens
			var a: Array = spots[maxi(j - 1, 0)]
			var b: Array = spots[mini(j + 1, spots.size() - 1)]
			var long := maxf((b[0] as Vector3).distance_to(a[0]), 0.001)
			var wider: float = ((b[1] as Vector2).x + (b[1] as Vector2).y - (a[1] as Vector2).x - (a[1] as Vector2).y) / 2.0 / long
			for i in many: n[o + j * many + i] = (n[o + j * many + i] - (spots[j][2] as Vector3) * clampf(wider, -3.0, 3.0)).normalized()
		for j in spots.size() - 1:
			for i in many:
				var a := o + j * many + i
				var b := o + j * many + (i + 1) % many
				idx.append_array([a, b, a + many, b, b + many, a + many])
		if cap >= 0.0:
			for end in 2:
				var s: Array = spots[0] if end == 0 else spots[-1]
				var out: Vector3 = s[2] * (-1.0 if end == 0 else 1.0)
				var from := o if end == 0 else o + (spots.size() - 1) * many
				var top := v.size()
				v.append(s[0] + out * minf((s[1] as Vector2).x, (s[1] as Vector2).y) * cap * 0.35)
				n.append(out)
				uv.append(Vector2(tone, bone))
				uv2.append(only)
				for i in many: idx.append_array([top, from + (i + 1) % many, from + i] if end == 0 else [top, from + i, from + (i + 1) % many])

	func ball(at: Vector3, r: Vector3, tone: int, bone: int) -> void:
		var pts := [at - Vector3(0, r.y * 0.62, 0), at, at + Vector3(0, r.y * 0.62, 0)]
		var w := Vector2(r.x, r.z)
		if fine: loft(pts, [w * 0.78, w, w * 0.78], tone, bone, 0.6, 6, 1)
		else: loft([pts[0], pts[2]], [w * 0.9, w * 0.9], tone, bone, 0.9)

	func box(at: Vector3, size: Vector3, tone: int, bone: int, turn := Basis()) -> void:
		var b := BoxMesh.new()
		b.size = size
		var a := b.get_mesh_arrays()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh(m, tone, bone, Transform3D(turn, at))

	## A flat shape on the face or on a thing, seen from `out`.
	func flat(points: Array, out: Vector3, tone: int, bone: int) -> void:
		var o := v.size()
		for p: Vector3 in points:
			v.append(p)
			n.append(out.normalized())
			uv.append(Vector2(tone, bone))
			uv2.append(only)
		var turned: bool = ((points[2] - points[0]) as Vector3).cross(points[1] - points[0]).dot(out) < 0.0
		for i in range(1, points.size() - 1): idx.append_array([o, o + i + 1, o + i] if turned else [o, o + i, o + i + 1])

	func wheel(at: Vector3, r: float, wide: float, bone: int) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = wide
		c.radial_segments = 9 if fine else 6
		c.rings = 0
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.get_mesh_arrays())
		mesh(m, Tone.DARK, bone, Transform3D(Basis(Vector3.BACK, PI / 2.0), at))

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## near: with a face and round limbs; else for the distance.
static func figure(near: bool) -> ArrayMesh:
	if _meshes.has(near): return _meshes[near]
	var s := Sewing.new()
	s.fine = near
	s.sides = 8 if near else 5
	s.steps = 2 if near else 1
	_body(s)
	_head(s)
	_hair(s)
	_hats(s)
	_clothes(s)
	_bags(s)
	_props(s)
	_meshes[near] = s.done()
	return _meshes[near]


static func _body(s: Sewing) -> void:
	for e: int in [-1, 1]:
		var leg := Bone.LEFT_LEG if e < 0 else Bone.RIGHT_LEG
		var arm := Bone.LEFT_ARM if e < 0 else Bone.RIGHT_ARM
		s.choose(Group.ALWAYS, [])
		s.loft([Vector3(e * 0.085, 0.91, 0.005), Vector3(e * 0.088, 0.70, -0.008), Vector3(e * 0.086, 0.47, -0.012), Vector3(e * 0.086, 0.30, 0.012), Vector3(e * 0.086, 0.09, 0.012)],
			[Vector2(0.092, 0.098), Vector2(0.079, 0.083), Vector2(0.056, 0.060), Vector2(0.056, 0.060), Vector2(0.042, 0.046)], Tone.SHIN, leg, 0.0)
		s.mesh(Shape.soft_box(Vector3(0.095, 0.085, 0.25), 0.45) if s.fine else _block(Vector3(0.09, 0.08, 0.24)), Tone.SHOE, leg, Transform3D(Basis(), Vector3(e * 0.088, 0.045, -0.045)))
		for woman in 2:
			var x := e * (0.172 if woman else 0.200)
			s.choose(Group.BUILD, [woman])
			var thick := 0.90 if woman else 1.06
			s.loft([Vector3(x - e * 0.022, 1.385, 0), Vector3(x + e * 0.012, 1.325, 0.004), Vector3(x + e * 0.034, 1.12, 0.012)], [0.040 * thick, 0.050 * thick, 0.041 * thick], Tone.TOP, arm, 0.5)
			s.loft([Vector3(x + e * 0.036, 1.13, 0.012), Vector3(x + e * 0.038, 1.02, 0.002), Vector3(x + e * 0.036, 0.90, -0.014)], [0.041 * thick, 0.038 * thick, 0.028 * thick], Tone.FOREARM, arm, 0.0)
			s.loft([Vector3(x + e * 0.036, 0.905, -0.014), Vector3(x + e * 0.034, 0.855, -0.022), Vector3(x + e * 0.028, 0.80, -0.028)], [Vector2(0.024, 0.028), Vector2(0.026, 0.040), Vector2(0.018, 0.028)], Tone.SKIN, arm, 0.7)
	s.choose(Group.BUILD, [0])
	s.loft([Vector3(0, 0.885, 0), Vector3(0, 0.99, 0), Vector3(0, 1.12, -0.004), Vector3(0, 1.28, -0.006), Vector3(0, 1.375, 0.002), Vector3(0, 1.435, 0.006), Vector3(0, 1.485, 0.008)],
		[Vector2(0.180, 0.132), Vector2(0.170, 0.122), Vector2(0.166, 0.114), Vector2(0.190, 0.122), Vector2(0.190, 0.100), Vector2(0.125, 0.078), Vector2(0.056, 0.055)], Tone.TOP, Bone.BODY, 0.0, 10)
	s.choose(Group.BUILD, [1])
	s.loft([Vector3(0, 0.925, 0), Vector3(0, 0.99, 0), Vector3(0, 1.10, 0.002), Vector3(0, 1.265, -0.022), Vector3(0, 1.375, 0.000), Vector3(0, 1.430, 0.006), Vector3(0, 1.480, 0.008)],
		[Vector2(0.180, 0.130), Vector2(0.158, 0.114), Vector2(0.126, 0.094), Vector2(0.156, 0.118), Vector2(0.156, 0.090), Vector2(0.104, 0.070), Vector2(0.048, 0.048)], Tone.TOP, Bone.BODY, 0.0, 10)
	s.choose(Group.ALWAYS, [])
	s.loft([Vector3(0, 1.43, 0.008), Vector3(0, 1.54, -0.004)], [0.049, 0.045], Tone.SKIN, Bone.BODY, 0.0)
	s.choose(Group.FLAG, [2])
	s.loft([Vector3(0, 1.425, 0.004), Vector3(0, 1.465, 0.0), Vector3(0, 1.505, 0.0)], [Vector2(0.085, 0.082), Vector2(0.094, 0.090), Vector2(0.076, 0.074)], Tone.EXTRA, Bone.BODY, 0.3)
	s.loft([Vector3(0.05, 1.45, -0.085), Vector3(0.055, 1.33, -0.130), Vector3(0.060, 1.17, -0.135)], [Vector2(0.036, 0.016), Vector2(0.040, 0.016), Vector2(0.042, 0.014)], Tone.EXTRA, Bone.BODY, 0.0)


static func _block(size: Vector3) -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = size
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.get_mesh_arrays())
	return m


const FACE := Vector3(0.0, 1.62, -0.018)      # middle of the head at the height of the eyes

## A point on the skin of the face.
static func _on_face(x: float, y: float, off := 0.003) -> Vector3:
	var h := clampf((y - 1.50) / 0.26, 0.0, 1.0)
	var r := Vector2(lerpf(0.048, 0.088, smoothstep(0.0, 0.42, h)), lerpf(0.056, 0.092, smoothstep(0.0, 0.42, h)))
	return Vector3(x, y, lerpf(-0.030, -0.012, smoothstep(0.0, 0.6, h)) - r.y * sqrt(maxf(1.0 - (x / r.x) * (x / r.x), 0.05)) - off)


static func _head(s: Sewing) -> void:
	var b := Bone.HEAD
	s.choose(Group.ALWAYS, [])
	s.loft([Vector3(0, 1.505, -0.034), Vector3(0, 1.545, -0.024), Vector3(0, 1.605, -0.014), Vector3(0, 1.67, -0.010), Vector3(0, 1.735, -0.004)],
		[Vector2(0.036, 0.040), Vector2(0.066, 0.070), Vector2(0.087, 0.091), Vector2(0.090, 0.095), Vector2(0.070, 0.076)], Tone.SKIN, b, 0.9, 12)
	if not s.fine:
		for e: int in [-1, 1]: s.flat([_on_face(e * 0.024, 1.592, 0.012), _on_face(e * 0.052, 1.592, 0.012), _on_face(e * 0.052, 1.636, 0.012), _on_face(e * 0.024, 1.636, 0.012)], Vector3(e * 0.35, 0, -1), Tone.INK, b)
		return
	for e: int in [-1, 1]:
		s.ball(Vector3(e * 0.090, 1.606, 0.004), Vector3(0.012, 0.024, 0.017), Tone.SKIN, b)
		var eye := []
		var shine := []
		var white := []
		for i in 10:
			var a := i * TAU / 10.0
			eye.append(_on_face(e * 0.0375 + cos(a) * 0.0145, 1.614 + sin(a) * 0.0225, 0.0045))
			white.append(_on_face(e * 0.0385 + cos(a) * 0.0205, 1.613 + sin(a) * 0.0235, 0.003))
			shine.append(_on_face(e * 0.0375 - 0.004 + cos(a) * 0.0052, 1.623 + sin(a) * 0.0070, 0.006))
		s.flat(white, Vector3(e * 0.35, 0, -1), Tone.WHITE, b)
		s.flat(eye, Vector3(e * 0.35, 0, -1), Tone.INK, b)
		s.flat(shine, Vector3(e * 0.35, 0, -1), Tone.WHITE, b)
		s.flat([_on_face(e * 0.017, 1.6345, 0.006), _on_face(e * 0.061, 1.6335, 0.006), _on_face(e * 0.056, 1.6385, 0.006), _on_face(e * 0.036, 1.6425, 0.006), _on_face(e * 0.018, 1.6385, 0.006)], Vector3(e * 0.3, 0, -1), Tone.INK, b)      # the lid
		s.flat([_on_face(e * 0.020, 1.661, 0.004), _on_face(e * 0.053, 1.657, 0.004), _on_face(e * 0.048, 1.665, 0.004), _on_face(e * 0.021, 1.669, 0.004)], Vector3(e * 0.3, 0, -1), Tone.HAIR, b)
		s.flat([_on_face(e * 0.046, 1.576, 0.003), _on_face(e * 0.066, 1.578, 0.003), _on_face(e * 0.066, 1.588, 0.003), _on_face(e * 0.046, 1.588, 0.003)], Vector3(e * 0.4, 0, -1), Tone.LIPS, b)
	s.flat([_on_face(-0.004, 1.583, 0.004), _on_face(0.005, 1.583, 0.004), Vector3(0.0, 1.594, _on_face(0, 1.59).z - 0.010)], Vector3(0, -0.6, -1), Tone.LIPS, b)
	s.flat([_on_face(-0.018, 1.556, 0.004), _on_face(-0.007, 1.551, 0.004), _on_face(0.007, 1.551, 0.004), _on_face(0.018, 1.556, 0.004), _on_face(0.007, 1.5555, 0.004), _on_face(-0.007, 1.5555, 0.004)], Vector3.FORWARD, Tone.INK, b)
	s.choose(Group.FLAG, [0])
	s.loft([Vector3(0, 1.488, -0.040), Vector3(0, 1.525, -0.034), Vector3(0, 1.566, -0.012)], [Vector2(0.034, 0.038), Vector2(0.064, 0.074), Vector2(0.086, 0.080)], Tone.HAIR, b, 0.6)
	s.choose(Group.FLAG, [1])
	for e: int in [-1, 1]:
		var ring := []
		for i in 9: ring.append(_on_face(e * 0.0385 + cos(i * TAU / 8.0) * 0.027, 1.612 + sin(i * TAU / 8.0) * 0.025, 0.012))
		for i in 8: s.flat([ring[i], ring[i + 1], (ring[i + 1] as Vector3).lerp(_on_face(e * 0.0385, 1.612, 0.012), 0.16), (ring[i] as Vector3).lerp(_on_face(e * 0.0385, 1.612, 0.012), 0.16)], Vector3.FORWARD, Tone.INK, b)
		s.box(Vector3(e * 0.087, 1.616, -0.045), Vector3(0.004, 0.006, 0.09), Tone.INK, b, Basis(Vector3.UP, e * -0.18))
	s.box(Vector3(0, 1.616, _on_face(0, 1.616, 0.010).z), Vector3(0.022, 0.005, 0.005), Tone.INK, b)


static func _hair(s: Sewing) -> void:
	var b := Bone.HEAD
	var t := Tone.HAIR
	var h := Hair
	s.choose(Group.HAIR, [h.SHORT, h.LONG, h.BUN, h.PONYTAIL, h.BOB, h.PARTED, h.PIGTAILS, h.SPIKY, h.CURLY])      # the cap of hair
	s.loft([Vector3(0, 1.565, 0.040), Vector3(0, 1.630, 0.026), Vector3(0, 1.700, 0.010), Vector3(0, 1.758, 0.004)],
		[Vector2(0.066, 0.046), Vector2(0.097, 0.082), Vector2(0.101, 0.101), Vector2(0.074, 0.080)], t, b, 0.8, 11)
	if s.fine:
		s.choose(Group.HAIR, [h.SHORT, h.SPIKY, h.PONYTAIL, h.PIGTAILS, h.LONG])                        # a fringe of locks
		for i in 5:
			var x := (i - 2) * 0.033
			s.loft([Vector3(x * 0.8, 1.735, -0.072), Vector3(x, 1.700, -0.098 + absf(x) * 0.35), Vector3(x + 0.008 * (1 if i % 2 else -1), 1.655 + 0.012 * (i % 2), -0.103 + absf(x) * 0.42)], [Vector2(0.022, 0.014), Vector2(0.021, 0.012), Vector2(0.004, 0.004)], t, b, 0.4)
	s.choose(Group.HAIR, [h.PARTED, h.BOB, h.BUN])                                                    # combed to a side
	s.loft([Vector3(0.050, 1.755, -0.050), Vector3(0.010, 1.735, -0.086), Vector3(-0.055, 1.695, -0.082), Vector3(-0.090, 1.630, -0.040)], [Vector2(0.030, 0.022), Vector2(0.032, 0.022), Vector2(0.026, 0.018), Vector2(0.008, 0.012)], t, b, 0.6)
	s.loft([Vector3(0.050, 1.755, -0.050), Vector3(0.080, 1.700, -0.060), Vector3(0.094, 1.635, -0.030)], [Vector2(0.022, 0.022), Vector2(0.020, 0.020), Vector2(0.008, 0.012)], t, b, 0.6)
	s.choose(Group.HAIR, [h.PARTED])
	s.loft([Vector3(0.045, 1.770, -0.055), Vector3(-0.03, 1.795, -0.045), Vector3(-0.075, 1.755, 0.0)], [0.026, 0.034, 0.020], t, b, 0.7)
	s.choose(Group.HAIR, [h.LONG])
	s.loft([Vector3(0, 1.70, 0.050), Vector3(0, 1.56, 0.075), Vector3(0, 1.42, 0.112), Vector3(0, 1.27, 0.132)], [Vector2(0.096, 0.055), Vector2(0.108, 0.048), Vector2(0.112, 0.036), Vector2(0.070, 0.018)], t, b, 0.4)
	for e: int in [-1, 1]:
		s.choose(Group.HAIR, [h.LONG])
		s.loft([Vector3(e * 0.080, 1.68, -0.030), Vector3(e * 0.099, 1.58, -0.026), Vector3(e * 0.104, 1.46, -0.030)], [Vector2(0.016, 0.026), Vector2(0.016, 0.028), Vector2(0.006, 0.012)], t, b, 0.4)
		s.choose(Group.HAIR, [h.BOB])
		s.loft([Vector3(e * 0.070, 1.69, 0.000), Vector3(e * 0.098, 1.60, -0.008), Vector3(e * 0.094, 1.515, -0.016)], [Vector2(0.030, 0.050), Vector2(0.024, 0.056), Vector2(0.012, 0.034)], t, b, 0.5)
		s.choose(Group.HAIR, [h.PIGTAILS])
		s.ball(Vector3(e * 0.098, 1.690, 0.030), Vector3(0.018, 0.018, 0.018), Tone.EXTRA, b)
		s.loft([Vector3(e * 0.105, 1.690, 0.030), Vector3(e * 0.155, 1.640, 0.040), Vector3(e * 0.150, 1.530, 0.030)], [0.022, 0.034, 0.008], t, b, 0.6)
	s.choose(Group.HAIR, [h.BOB])
	s.loft([Vector3(0, 1.68, 0.055), Vector3(0, 1.59, 0.066), Vector3(0, 1.515, 0.056)], [Vector2(0.088, 0.050), Vector2(0.098, 0.044), Vector2(0.080, 0.026)], t, b, 0.4)
	s.choose(Group.HAIR, [h.BUN])
	s.ball(Vector3(0, 1.765, 0.078), Vector3(0.050, 0.046, 0.048), t, b)
	s.choose(Group.HAIR, [h.PONYTAIL])
	s.ball(Vector3(0, 1.700, 0.112), Vector3(0.020, 0.020, 0.018), Tone.EXTRA, b)
	s.loft([Vector3(0, 1.705, 0.112), Vector3(0, 1.680, 0.165), Vector3(0, 1.560, 0.185), Vector3(0, 1.430, 0.160)], [0.024, 0.038, 0.034, 0.008], t, b, 0.6)
	s.choose(Group.HAIR, [h.CURLY])
	for i in (12 if s.fine else 5):
		var a := i * 2.4
		var y := 1.80 - i * (0.018 if s.fine else 0.045)
		var r := 0.036 + 0.060 * minf(i / 4.0, 1.0)
		if i > 3 and cos(a) < -0.45: a += 1.6                                                         # not over the eyes
		s.ball(Vector3(sin(a) * r, y, cos(a) * r + 0.008), Vector3(0.052, 0.050, 0.052), t, b)
	s.choose(Group.HAIR, [h.SPIKY])
	for i in 7:
		var a := i * 0.9 - 0.4
		s.loft([Vector3(sin(a) * 0.05, 1.735, cos(a) * 0.05), Vector3(sin(a) * 0.085, 1.785, cos(a) * 0.085), Vector3(sin(a) * 0.125, 1.815, cos(a) * 0.115 - 0.02)], [0.034, 0.022, 0.003], t, b, 0.0)
	s.choose(Group.HAIR, [h.WREATH])
	s.loft([Vector3(0, 1.570, 0.040), Vector3(0, 1.615, 0.034), Vector3(0, 1.655, 0.034)], [Vector2(0.070, 0.050), Vector2(0.098, 0.072), Vector2(0.094, 0.070)], t, b, 0.5)


static func _hats(s: Sewing) -> void:
	var b := Bone.HEAD
	s.choose(Group.HAT, [Hat.CAP])
	s.loft([Vector3(0, 1.678, 0.004), Vector3(0, 1.730, 0.002), Vector3(0, 1.785, 0.002)], [Vector2(0.107, 0.112), Vector2(0.104, 0.108), Vector2(0.060, 0.064)], Tone.HAT, b, 0.5, 10)
	s.loft([Vector3(0, 1.690, -0.080), Vector3(0, 1.684, -0.135), Vector3(0, 1.672, -0.182)], [Vector2(0.088, 0.010), Vector2(0.080, 0.008), Vector2(0.040, 0.005)], Tone.HAT, b, 0.3)
	s.choose(Group.HAT, [Hat.BEANIE, Hat.BOBBLE])
	s.loft([Vector3(0, 1.662, 0.004), Vector3(0, 1.700, 0.004)], [Vector2(0.109, 0.113), Vector2(0.110, 0.114)], Tone.EXTRA, b, 0.3, 10)
	s.loft([Vector3(0, 1.695, 0.004), Vector3(0, 1.755, 0.008), Vector3(0, 1.815, 0.018)], [Vector2(0.106, 0.110), Vector2(0.098, 0.102), Vector2(0.050, 0.052)], Tone.HAT, b, 0.7, 10)
	s.choose(Group.HAT, [Hat.BOBBLE, Hat.SANTA])
	s.ball(Vector3(0, 1.862, 0.024), Vector3(0.036, 0.036, 0.036), Tone.WHITE, b)
	s.choose(Group.HAT, [Hat.SANTA])
	s.loft([Vector3(0, 1.665, 0.004), Vector3(0, 1.705, 0.004)], [Vector2(0.112, 0.116), Vector2(0.112, 0.116)], Tone.WHITE, b, 0.5, 10)
	s.loft([Vector3(0, 1.700, 0.004), Vector3(0, 1.775, 0.008), Vector3(0, 1.855, 0.024)], [Vector2(0.104, 0.108), Vector2(0.078, 0.080), Vector2(0.020, 0.020)], Tone.LIPS, b, 0.5, 10)
	s.choose(Group.HAT, [Hat.SUNHAT])
	s.loft([Vector3(0, 1.688, 0.004), Vector3(0, 1.700, 0.004)], [Vector2(0.200, 0.205), Vector2(0.196, 0.200)], Tone.HAT, b, 0.2, 12)
	s.loft([Vector3(0, 1.695, 0.004), Vector3(0, 1.725, 0.004)], [Vector2(0.110, 0.114), Vector2(0.108, 0.112)], Tone.EXTRA, b, 0.0, 10)
	s.loft([Vector3(0, 1.722, 0.004), Vector3(0, 1.770, 0.004), Vector3(0, 1.800, 0.004)], [Vector2(0.107, 0.111), Vector2(0.098, 0.102), Vector2(0.070, 0.074)], Tone.HAT, b, 0.4, 10)
	s.choose(Group.HAT, [Hat.HOOD])                                                                    # a hood or a headscarf
	s.loft([Vector3(0, 1.470, 0.020), Vector3(0, 1.545, 0.034), Vector3(0, 1.640, 0.028), Vector3(0, 1.725, 0.010), Vector3(0, 1.785, 0.004)],
		[Vector2(0.092, 0.080), Vector2(0.100, 0.082), Vector2(0.110, 0.098), Vector2(0.107, 0.110), Vector2(0.060, 0.066)], Tone.HAT, b, 0.6, 11)
	for e: int in [-1, 1]:
		s.loft([Vector3(e * 0.03, 1.735, -0.092), Vector3(e * 0.085, 1.665, -0.066), Vector3(e * 0.083, 1.570, -0.058), Vector3(e * 0.035, 1.500, -0.072)], [0.017, 0.017, 0.017, 0.017], Tone.HAT, b, 0.4)
	s.choose(Group.HAT, [Hat.FLATCAP])
	s.loft([Vector3(0, 1.692, 0.006), Vector3(0, 1.728, 0.000), Vector3(0, 1.762, 0.000)], [Vector2(0.108, 0.114), Vector2(0.116, 0.126), Vector2(0.082, 0.096)], Tone.HAT, b, 0.4, 10)
	s.loft([Vector3(0, 1.702, -0.090), Vector3(0, 1.690, -0.142)], [Vector2(0.080, 0.012), Vector2(0.056, 0.007)], Tone.HAT, b, 0.4)


static func _clothes(s: Sewing) -> void:
	var k := Bone.SKIRT
	s.choose(Group.LOWER, [Lower.TROUSERS, Lower.SHORTS])
	s.loft([Vector3(0, 0.845, 0), Vector3(0, 0.955, 0)], [Vector2(0.168, 0.114), Vector2(0.160, 0.110)], Tone.TROUSERS, Bone.BODY, 0.5, 9)
	s.choose(Group.LOWER, [Lower.SKIRT])
	s.loft([Vector3(0, 1.02, 0), Vector3(0, 0.90, 0), Vector3(0, 0.56, 0)], [Vector2(0.162, 0.120), Vector2(0.200, 0.150), Vector2(0.255, 0.205)], Tone.TROUSERS, k, 0.0, 11)
	s.choose(Group.LOWER, [Lower.DRESS])
	s.loft([Vector3(0, 1.10, 0), Vector3(0, 0.90, 0), Vector3(0, 0.55, 0)], [Vector2(0.130, 0.098), Vector2(0.200, 0.150), Vector2(0.268, 0.215)], Tone.TOP, k, 0.0, 11)
	s.choose(Group.LOWER, [Lower.LONG_DRESS])
	s.loft([Vector3(0, 1.10, 0), Vector3(0, 0.90, 0), Vector3(0, 0.55, 0), Vector3(0, 0.22, 0)], [Vector2(0.130, 0.098), Vector2(0.200, 0.150), Vector2(0.232, 0.185), Vector2(0.270, 0.220)], Tone.TOP, k, 0.0, 11)
	s.choose(Group.LOWER, [Lower.COAT])
	s.loft([Vector3(0, 1.42, 0.004), Vector3(0, 1.28, -0.004), Vector3(0, 1.08, 0), Vector3(0, 0.90, 0), Vector3(0, 0.52, 0.004)], [Vector2(0.176, 0.110), Vector2(0.200, 0.136), Vector2(0.182, 0.130), Vector2(0.200, 0.150), Vector2(0.232, 0.185)], Tone.TOP, k, 0.1, 11)
	s.choose(Group.LOWER, [Lower.JACKET])
	s.loft([Vector3(0, 1.43, 0.004), Vector3(0, 1.30, -0.008), Vector3(0, 1.10, 0), Vector3(0, 0.86, 0)], [Vector2(0.182, 0.114), Vector2(0.210, 0.150), Vector2(0.200, 0.146), Vector2(0.192, 0.140)], Tone.TOP, Bone.BODY, 0.2, 11)
	s.choose(Group.LOWER, [Lower.JACKET, Lower.COAT])                                                  # collar and buttons
	s.loft([Vector3(0, 1.435, 0.006), Vector3(0, 1.495, 0.008)], [Vector2(0.084, 0.080), Vector2(0.076, 0.072)], Tone.TOP, Bone.BODY, 0.0)
	if s.fine:
		for i in 4: s.box(Vector3(0.018, 1.33 - i * 0.10, -0.152 + i * 0.002), Vector3(0.018, 0.018, 0.010), Tone.DARK, k if i > 1 else Bone.BODY)
	for e: int in [-1, 1]:
		s.choose(Group.LOWER, [Lower.SHORTS])
		s.loft([Vector3(e * 0.085, 0.91, 0.0), Vector3(e * 0.090, 0.70, -0.006), Vector3(e * 0.090, 0.54, -0.010)], [Vector2(0.098, 0.106), Vector2(0.094, 0.100), Vector2(0.088, 0.092)], Tone.TROUSERS, Bone.LEFT_LEG if e < 0 else Bone.RIGHT_LEG, 0.0)


static func _bags(s: Sewing) -> void:
	s.choose(Group.BAG, [Bag.RUCKSACK])
	s.mesh(Shape.soft_box(Vector3(0.27, 0.40, 0.17), 0.3) if s.fine else _block(Vector3(0.26, 0.38, 0.16)), Tone.EXTRA, Bone.BODY, Transform3D(Basis(), Vector3(0, 1.22, 0.195)))
	if s.fine:
		s.mesh(Shape.soft_box(Vector3(0.21, 0.16, 0.06), 0.3), Tone.HAT, Bone.BODY, Transform3D(Basis(), Vector3(0, 1.12, 0.290)))
		for e: int in [-1, 1]: s.loft([Vector3(e * 0.10, 1.40, 0.11), Vector3(e * 0.105, 1.445, 0.0), Vector3(e * 0.115, 1.34, -0.124), Vector3(e * 0.145, 1.14, -0.09)], [0.014, 0.014, 0.014, 0.012], Tone.HAT, Bone.BODY, 0.0)
	s.choose(Group.BAG, [Bag.SHOULDER])
	s.mesh(Shape.soft_box(Vector3(0.09, 0.20, 0.26), 0.3) if s.fine else _block(Vector3(0.08, 0.2, 0.26)), Tone.EXTRA, Bone.BODY, Transform3D(Basis(), Vector3(-0.225, 0.93, 0.02)))
	s.loft([Vector3(-0.21, 1.02, -0.05), Vector3(-0.06, 1.25, -0.145), Vector3(0.09, 1.445, -0.06), Vector3(0.10, 1.44, 0.05), Vector3(-0.05, 1.25, 0.130), Vector3(-0.21, 1.02, 0.09)], [0.010, 0.010, 0.010, 0.010, 0.010, 0.010], Tone.BROWN, Bone.BODY, 0.0)
	for x: Array in [[[Bag.SHOPPING, Bag.TWO], Bone.LEFT_HAND, Tone.EXTRA], [[Bag.TWO], Bone.RIGHT_HAND, Tone.HAT], [[Bag.TOTE], Bone.LEFT_HAND, Tone.WHITE]]:
		s.choose(Group.BAG, x[0])
		s.box(Vector3(0, -0.36, 0), Vector3(0.11, 0.32, 0.27), x[2], x[1])
		if s.fine:
			for e: int in [-1, 1]:
				s.box(Vector3(e * 0.04, -0.11, 0.055), Vector3(0.008, 0.20, 0.008), Tone.BROWN, x[1], Basis(Vector3.RIGHT, 0.22))
				s.box(Vector3(e * 0.04, -0.11, -0.055), Vector3(0.008, 0.20, 0.008), Tone.BROWN, x[1], Basis(Vector3.RIGHT, -0.22))
				s.flat([Vector3(e * 0.057, -0.42, -0.07), Vector3(e * 0.057, -0.42, 0.07), Vector3(e * 0.057, -0.32, 0.07), Vector3(e * 0.057, -0.32, -0.07)], Vector3(e, 0, 0), Tone.WHITE if x[2] != Tone.WHITE else Tone.EXTRA, x[1])
	s.choose(Group.BAG, [Bag.SUITCASE])
	s.box(Vector3(-0.24, 0.40, 0.52), Vector3(0.36, 0.60, 0.24), Tone.EXTRA, Bone.GROUND, Basis(Vector3.RIGHT, 0.35))
	s.box(Vector3(-0.24, 0.80, 0.30), Vector3(0.20, 0.02, 0.02), Tone.DARK, Bone.GROUND)
	for e: int in [-1, 1]:
		s.box(Vector3(-0.24 + e * 0.09, 0.74, 0.37), Vector3(0.014, 0.22, 0.014), Tone.METAL, Bone.GROUND, Basis(Vector3.RIGHT, 0.75))
		s.wheel(Vector3(-0.24 + e * 0.15, 0.05, 0.68), 0.05, 0.03, Bone.GROUND)


static func _props(s: Sewing) -> void:
	var g := Bone.GROUND
	s.choose(Group.PROP, [Prop.UMBRELLA])                                   # its handle at the hand
	s.loft([Vector3(0, -0.10, 0), Vector3(0.0, 0.40, 0), Vector3(0, 0.92, 0)], [0.013, 0.009, 0.009], Tone.DARK, Bone.RIGHT_HAND, 0.0)
	for i in 8:
		var a := i * TAU / 8.0
		var b := (i + 1) * TAU / 8.0
		var p := Vector3(sin(a) * 0.52, 0.66, cos(a) * 0.52)
		var q := Vector3(sin(b) * 0.52, 0.66, cos(b) * 0.52)
		var top := Vector3(0, 0.90, 0)
		var m1 := Vector3(sin(a) * 0.30, 0.835, cos(a) * 0.30)
		var m2 := Vector3(sin(b) * 0.30, 0.835, cos(b) * 0.30)
		var out := p + q + Vector3.UP * 0.6
		var low := Vector3.DOWN * 0.035
		s.flat([top, m1, m2], out, Tone.EXTRA, Bone.RIGHT_HAND)
		s.flat([m1, p, q, m2], out, Tone.EXTRA, Bone.RIGHT_HAND)
		s.flat([top + low, p + low * 0.4, q + low * 0.4], -out, Tone.DARK, Bone.RIGHT_HAND)
	s.choose(Group.PROP, [Prop.ROLLATOR])
	for e: int in [-1, 1]:
		s.loft([Vector3(e * 0.25, 0.94, -0.30), Vector3(e * 0.25, 0.90, -0.44), Vector3(e * 0.26, 0.10, -0.72)], [0.016, 0.016, 0.016], Tone.METAL, g, 0.0)
		s.loft([Vector3(e * 0.25, 0.62, -0.53), Vector3(e * 0.26, 0.10, -0.24)], [0.015, 0.015], Tone.METAL, g, 0.0)
		s.loft([Vector3(e * 0.25, 0.945, -0.24), Vector3(e * 0.25, 0.940, -0.36)], [0.022, 0.022], Tone.DARK, g, 0.4)
		for z: float in [-0.24, -0.72]: s.wheel(Vector3(e * 0.265, 0.10, z), 0.10, 0.035, g)
	s.box(Vector3(0, 0.60, -0.48), Vector3(0.46, 0.04, 0.24), Tone.DARK, g)
	s.box(Vector3(0, 0.48, -0.62), Vector3(0.38, 0.20, 0.16), Tone.EXTRA, g)
	s.choose(Group.PROP, [Prop.PRAM])
	s.mesh(Shape.soft_box(Vector3(0.42, 0.28, 0.78), 0.35), Tone.EXTRA, g, Transform3D(Basis(), Vector3(0, 0.74, -0.86)))
	s.loft([Vector3(0, 0.84, -1.10), Vector3(0, 1.03, -1.03), Vector3(0, 1.10, -0.86)], [Vector2(0.215, 0.12), Vector2(0.205, 0.17), Vector2(0.15, 0.08)], Tone.HAT, g, 0.5, 9)
	s.ball(Vector3(0, 0.90, -0.86), Vector3(0.075, 0.075, 0.075), Tone.SKIN, g)
	s.box(Vector3(0, 0.90, -0.66), Vector3(0.36, 0.05, 0.34), Tone.WHITE, g)
	s.box(Vector3(0, 0.97, -0.38), Vector3(0.44, 0.03, 0.03), Tone.DARK, g)
	for e: int in [-1, 1]:
		s.loft([Vector3(e * 0.21, 0.97, -0.38), Vector3(e * 0.21, 0.66, -0.66), Vector3(e * 0.21, 0.20, -1.16)], [0.012, 0.012, 0.012], Tone.METAL, g, 0.0)
		s.loft([Vector3(e * 0.21, 0.62, -0.98), Vector3(e * 0.21, 0.20, -0.56)], [0.012, 0.012], Tone.METAL, g, 0.0)
		for z: float in [-0.56, -1.16]: s.wheel(Vector3(e * 0.23, 0.17, z), 0.17, 0.04, g)
	s.choose(Group.PROP, [Prop.CUP])
	s.loft([Vector3(0, -0.02, -0.02), Vector3(0, 0.09, -0.02)], [0.030, 0.038], Tone.WHITE, Bone.RIGHT_HAND, 0.0)
	s.loft([Vector3(0, 0.02, -0.02), Vector3(0, 0.06, -0.02)], [0.036, 0.039], Tone.BROWN, Bone.RIGHT_HAND, 0.0)
	s.choose(Group.PROP, [Prop.BEER])
	s.loft([Vector3(0, -0.03, -0.02), Vector3(0, 0.07, -0.02)], [0.030, 0.032], Tone.BROWN, Bone.RIGHT_HAND, 0.0)
	s.loft([Vector3(0, 0.07, -0.02), Vector3(0, 0.105, -0.02)], [0.033, 0.033], Tone.WHITE, Bone.RIGHT_HAND, 0.0)
	s.choose(Group.PROP, [Prop.PHONE])
	s.box(Vector3(-0.02, 0.045, -0.02), Vector3(0.072, 0.140, 0.012), Tone.DARK, Bone.RIGHT_HAND, Basis(Vector3.RIGHT, -0.5))
	s.choose(Group.PROP, [Prop.BOOK])
	s.box(Vector3(-0.12, 0.05, -0.05), Vector3(0.26, 0.19, 0.02), Tone.EXTRA, Bone.RIGHT_HAND, Basis(Vector3.RIGHT, -0.6))
	s.box(Vector3(-0.12, 0.055, -0.035), Vector3(0.24, 0.17, 0.02), Tone.WHITE, Bone.RIGHT_HAND, Basis(Vector3.RIGHT, -0.6))
	s.choose(Group.PROP, [Prop.ICE])
	s.loft([Vector3(0, -0.05, -0.02), Vector3(0, 0.06, -0.02)], [0.006, 0.030], Tone.BROWN, Bone.RIGHT_HAND, 0.0)
	s.ball(Vector3(0, 0.085, -0.02), Vector3(0.040, 0.040, 0.040), Tone.LIPS, Bone.RIGHT_HAND)
	s.choose(Group.PROP, [Prop.BALLOON])
	s.box(Vector3(0, 0.55, 0), Vector3(0.004, 1.10, 0.004), Tone.WHITE, Bone.RIGHT_HAND)
	s.loft([Vector3(0, 1.08, 0), Vector3(0, 1.22, 0), Vector3(0, 1.42, 0), Vector3(0, 1.50, 0)], [0.02, 0.14, 0.17, 0.09], Tone.EXTRA, Bone.RIGHT_HAND, 0.7)
	s.choose(Group.PROP, [Prop.STICK])
	s.loft([Vector3(0, 0.03, 0.02), Vector3(0, 0.03, -0.09)], [0.014, 0.014], Tone.BROWN, Bone.RIGHT_HAND, 0.4)
	s.loft([Vector3(0, 0.03, -0.05), Vector3(0, -0.80, -0.07)], [0.012, 0.010], Tone.BROWN, Bone.RIGHT_HAND, 0.0)

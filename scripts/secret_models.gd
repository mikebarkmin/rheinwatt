class_name SecretModels extends RefCounted
## The figures of scripts/secrets.gd, front towards -z, y = 0 at the ground or the water line. All drawn here from curves.

const SKIN := Color("f2c9a5")
const BLACK := Color("23252e")
const SNOWY := Color("f7f6f1")
const GOLD := Color("f2c14b")
const LEATHER := Color("7a4a2c")
const COATS: PackedStringArray = ["e2574c", "3f77b8", "f0b43a", "5f9d6d", "c98fb0", "7a6bb0", "e2895a", "4fb0b8"]
const HAIR: PackedStringArray = ["5b3a24", "d9a64e", "2c2523", "a3552e"]


## Collects shapes, each in its own colour.
class Clay:
	var parts := []

	func ball(at: Vector3, r: Vector3, c: Color, turn := Basis(), n := 14) -> Clay:
		var rings := []
		for j in 9:
			var a := lerpf(-1.52, 1.52, j / 8.0)
			var ring := PackedVector3Array()
			for i in n: ring.append(Vector3(cos(i * TAU / n) * cos(a) * r.x, sin(a) * r.y, sin(i * TAU / n) * cos(a) * r.z))
			rings.append(ring)
		parts.append([Shape.skin(rings), Transform3D(turn, at), c])
		return self

	func tube(points: Array, radii: Array, c: Color, sides := 12, cap := 0.8, side := Vector3.RIGHT) -> Clay:
		parts.append([Shape.loft(points, radii, side, sides, 4, cap), Transform3D(), c])
		return self

	func box(at: Vector3, size: Vector3, c: Color, turn := Basis(), soft := 0.25) -> Clay:
		parts.append([Shape.soft_box(size, soft), Transform3D(turn, at), c])
		return self

	func ring(at: Vector3, r: float, thick: float, c: Color, axis := Vector3.RIGHT) -> Clay:
		var x := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.BACK).normalized()
		var y := axis.cross(x)
		var rings := []
		for j in 25:
			var d := x * cos(j * TAU / 24) + y * sin(j * TAU / 24)
			var line := PackedVector3Array()
			for i in 6: line.append(at + d * (r + cos(i * TAU / 6) * thick) + axis * sin(i * TAU / 6) * thick)
			rings.append(line)
		parts.append([Shape.skin(rings), Transform3D(), c])
		return self

	func mesh() -> ArrayMesh:
		return Props.merge(parts)

	func node(ink := 1.8) -> MeshInstance3D:
		var i := MeshInstance3D.new()
		i.mesh = mesh()
		var m := Cyclist.cel(Color.WHITE, 0.0, ink)
		m.set_shader_parameter("vertex_colors", true)
		i.material_override = m
		return i


## Shines by itself.
static func shine(c: Color, mesh: Mesh, alpha := 1.0) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i


static func bulb(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 5
	return s


static func _head(k: Clay, at: Vector3, r: float, hair: Color, skin := SKIN) -> void:
	k.ball(at, Vector3(r * 0.95, r * 1.05, r), skin)
	k.ball(at + Vector3(0, r * 0.28, r * 0.24), Vector3(r * 1.04, r * 0.92, r * 0.98), hair)
	for s: int in [-1, 1]: k.ball(at + Vector3(s * r * 0.36, r * 0.02, -r * 0.90), Vector3(r * 0.12, r * 0.18, r * 0.08), BLACK, Basis(), 8)


## A child with arms and legs spread like the spokes of a wheel, its middle at y = 0.
static func cartwheeler(n: int) -> Node3D:
	var k := Clay.new()
	var shirt := Color(COATS[n % COATS.size()])
	var legs := Color(["37424c", "3f5a8a", "6b4b6e"][n % 3])
	k.tube([Vector3(0, -0.10, 0), Vector3(0, 0.08, 0), Vector3(0, 0.27, 0)], [Vector2(0.105, 0.085), Vector2(0.115, 0.085), Vector2(0.125, 0.08)], shirt)
	for s: int in [-1, 1]:
		k.tube([Vector3(s * 0.11, 0.25, 0), Vector3(s * 0.26, 0.42, 0), Vector3(s * 0.39, 0.58, 0)], [0.045, 0.037, 0.030], shirt, 8)
		k.ball(Vector3(s * 0.42, 0.62, 0), Vector3(0.042, 0.05, 0.03), SKIN, Basis(), 8)
		k.tube([Vector3(s * 0.06, -0.08, 0), Vector3(s * 0.22, -0.32, 0), Vector3(s * 0.36, -0.55, 0)], [0.066, 0.052, 0.040], legs, 8)
		k.box(Vector3(s * 0.40, -0.61, -0.03), Vector3(0.08, 0.08, 0.17), SNOWY, Basis(Vector3.BACK, s * 0.6), 0.5)
	_head(k, Vector3(0, 0.42, 0), 0.115, Color(HAIR[n % HAIR.size()]))
	if n % 2 == 1:
		for s: int in [-1, 1]: k.tube([Vector3(s * 0.09, 0.47, 0.05), Vector3(s * 0.17, 0.44, 0.07), Vector3(s * 0.21, 0.36, 0.07)], [0.03, 0.034, 0.016], Color(HAIR[n % HAIR.size()]), 7)
	return k.node()


static func duck() -> Node3D:
	var yellow := Color("ffd23c")
	var beak := Color("f4862e")
	var k := Clay.new()
	k.tube([Vector3(0, 0.6, -3.4), Vector3(0, 1.1, -1.6), Vector3(0, 1.3, 1.0), Vector3(0, 2.0, 3.2), Vector3(0, 3.1, 4.5)],
		[Vector2(1.6, 1.5), Vector2(3.0, 2.3), Vector2(3.2, 2.5), Vector2(1.9, 1.5), Vector2(0.4, 0.3)], yellow, 20)
	k.ball(Vector3(0, 5.2, -2.0), Vector3(2.15, 2.1, 2.2), yellow, Basis(), 20)
	k.tube([Vector3(0, 2.6, -1.9), Vector3(0, 4.0, -2.0)], [1.9, 1.6], yellow, 18)
	k.ball(Vector3(0, 4.85, -4.3), Vector3(1.15, 0.26, 1.0), beak, Basis(Vector3.RIGHT, 0.12))
	k.ball(Vector3(0, 4.55, -4.1), Vector3(0.95, 0.20, 0.75), Color("d96c20"), Basis(Vector3.RIGHT, -0.10))
	for s: int in [-1, 1]:
		k.ball(Vector3(s * 1.05, 5.75, -3.72), Vector3(0.36, 0.48, 0.26), BLACK)
		k.ball(Vector3(s * 0.98, 5.92, -3.96), Vector3(0.12, 0.14, 0.08), SNOWY, Basis(), 8)
		k.tube([Vector3(s * 2.75, 1.9, -1.2), Vector3(s * 3.25, 1.9, 0.6), Vector3(s * 2.9, 2.6, 2.6)], [Vector2(0.30, 0.8), Vector2(0.42, 1.15), Vector2(0.14, 0.35)], Color("f7bd22"), 12)
	return k.node(2.2)


static func monster() -> Node3D:
	var green := Color("3f9a86")
	var belly := Color("bfe0b4")
	var k := Clay.new()
	k.tube([Vector3(0, -3, -1), Vector3(0, 1.5, -2.2), Vector3(0, 5.0, -2.4), Vector3(0, 7.6, -3.2), Vector3(0, 8.3, -4.6)], [1.7, 1.35, 0.95, 0.85, 0.9], green, 16)
	k.tube([Vector3(0, -3, -2.0), Vector3(0, 1.5, -2.85), Vector3(0, 5.0, -2.82), Vector3(0, 7.0, -3.35)], [1.2, 0.95, 0.65, 0.45], belly, 14)
	k.ball(Vector3(0, 8.35, -5.3), Vector3(1.05, 0.95, 1.5), green)
	k.ball(Vector3(0, 8.0, -6.4), Vector3(0.85, 0.62, 0.95), belly)
	for s: int in [-1, 1]:
		k.ball(Vector3(s * 0.62, 9.05, -5.6), Vector3(0.40, 0.46, 0.40), SNOWY)
		k.ball(Vector3(s * 0.70, 9.08, -5.93), Vector3(0.19, 0.25, 0.12), BLACK, Basis(), 9)
		k.tube([Vector3(s * 0.35, 9.0, -4.6), Vector3(s * 0.5, 9.9, -4.4)], [0.12, 0.09], green, 8)
		k.ball(Vector3(s * 0.52, 10.0, -4.4), Vector3(0.22, 0.22, 0.22), GOLD, Basis(), 9)
		k.ball(Vector3(s * 0.32, 8.4, -7.2), Vector3(0.09, 0.09, 0.08), Color("2c6b5d"), Basis(), 7)
	for h: Array in [[4.0, 2.7, 1.75], [9.5, 2.1, 1.5], [14.4, 1.4, 1.1]]:
		k.tube([Vector3(0, -2.5, h[0] - 2.3), Vector3(0, h[1] * 0.75, h[0] - 1.0), Vector3(0, h[1] * 0.75, h[0] + 1.0), Vector3(0, -2.5, h[0] + 2.3)], [h[2]], green, 14)
	k.tube([Vector3(0, -2.0, 17.2), Vector3(0, 1.6, 18.2), Vector3(0, 2.6, 19.4)], [0.7, 0.45, 0.16], green, 10)
	for i in 5: k.tube([Vector3(0, 1.9 + i * 1.35, -1.05 - i * 0.12), Vector3(0, 2.35 + i * 1.35, -0.62 - i * 0.12)], [0.34, 0.05], GOLD, 7)
	return k.node(2.2)


static func ufo() -> Node3D:
	var out := Node3D.new()
	var k := Clay.new()
	k.tube([Vector3(0, -1.6, 0), Vector3(0, -0.9, 0), Vector3(0, 0, 0), Vector3(0, 0.7, 0), Vector3(0, 1.5, 0)], [2.0, 5.2, 7.6, 5.4, 2.7], Color("aab4c8"), 28, 0.1)
	k.ring(Vector3(0, 0, 0), 7.5, 0.28, Color("5d6880"), Vector3.UP)
	k.ball(Vector3(0, 2.0, 0), Vector3(0.8, 0.95, 0.75), Color("7fd069"))
	for s: int in [-1, 1]:
		k.ball(Vector3(s * 0.32, 2.2, -0.65), Vector3(0.20, 0.28, 0.12), BLACK, Basis(), 9)
		k.tube([Vector3(s * 0.3, 2.8, 0), Vector3(s * 0.5, 3.35, 0)], [0.07, 0.05], Color("7fd069"), 6)
	out.add_child(k.node(1.8))
	var dome := bulb(2.7)
	var glass := shine(Color("9fd8ff"), dome, 0.22)
	glass.position.y = 1.5
	out.add_child(glass)
	for i in 12:
		var l := shine([Color("ffd75e"), Color("7dffb0"), Color("ff7fa8")][i % 3], bulb(0.42))
		l.position = Vector3(sin(i * TAU / 12) * 6.3, -0.75, cos(i * TAU / 12) * 6.3)
		l.name = "lamp%d" % i
		out.add_child(l)
	var cone := CylinderMesh.new()
	cone.top_radius = 1.8
	cone.bottom_radius = 7.0
	cone.height = 34.0
	cone.cap_top = false
	cone.cap_bottom = false
	var beam := shine(Color("b7ffd9"), cone, 0.10)
	beam.position.y = -18.4
	beam.name = "beam"
	out.add_child(beam)
	return out


static func _deer(k: Clay, at: Vector3, first: bool) -> void:
	var fur := Color("9a6a42")
	k.tube([at + Vector3(0, 1.05, 0.55), at + Vector3(0, 1.10, 0), at + Vector3(0, 1.15, -0.5)], [0.23, 0.25, 0.22], fur, 10)
	k.tube([at + Vector3(0, 1.2, -0.5), at + Vector3(0, 1.62, -0.85)], [0.15, 0.11], fur, 9)
	k.ball(at + Vector3(0, 1.72, -1.02), Vector3(0.12, 0.13, 0.24), fur, Basis(Vector3.RIGHT, -0.25))
	k.ball(at + Vector3(0, 1.66, -1.27), Vector3(0.06, 0.06, 0.06), Color("ff3b2f") if first else BLACK, Basis(), 8)
	k.ball(at + Vector3(0, 1.2, 0.80), Vector3(0.07, 0.10, 0.07), SNOWY, Basis(), 7)
	for s: int in [-1, 1]:
		k.tube([at + Vector3(s * 0.06, 1.82, -0.95), at + Vector3(s * 0.26, 2.08, -0.88), at + Vector3(s * 0.24, 2.36, -0.95)], [0.03, 0.026, 0.016], Color("e6d3ae"), 6)
		k.tube([at + Vector3(s * 0.25, 2.10, -0.88), at + Vector3(s * 0.38, 2.25, -1.02)], [0.022, 0.014], Color("e6d3ae"), 6)
		k.tube([at + Vector3(s * 0.12, 1.0, -0.42), at + Vector3(s * 0.12, 0.68, -0.72), at + Vector3(s * 0.12, 0.45, -0.95)], [0.075, 0.05, 0.04], fur, 7)
		k.tube([at + Vector3(s * 0.12, 1.0, 0.50), at + Vector3(s * 0.12, 0.66, 0.78), at + Vector3(s * 0.12, 0.42, 1.06)], [0.085, 0.05, 0.04], fur, 7)
	k.ring(at + Vector3(0, 1.35, -0.62), 0.19, 0.03, Color("c8322c"), Vector3(0, 0.6, -0.8).normalized())


static func sleigh() -> Node3D:
	var out := Node3D.new()
	var red := Color("c8322c")
	var k := Clay.new()
	k.box(Vector3(0, 0.75, 0.2), Vector3(1.25, 0.55, 2.1), red, Basis(), 0.4)
	k.box(Vector3(0, 1.25, 1.15), Vector3(1.25, 0.75, 0.22), red, Basis(Vector3.RIGHT, -0.2), 0.4)
	k.tube([Vector3(0, 0.75, -0.9), Vector3(0, 1.15, -1.25), Vector3(0, 1.45, -1.15)], [Vector2(0.60, 0.12), Vector2(0.55, 0.10), Vector2(0.45, 0.08)], red)
	for s: int in [-1, 1]:
		k.tube([Vector3(s * 0.55, 0.12, 1.4), Vector3(s * 0.55, 0.10, -1.0), Vector3(s * 0.55, 0.32, -1.6), Vector3(s * 0.55, 0.68, -1.55)], [0.05], GOLD, 7)
		for z: float in [-0.5, 0.8]: k.tube([Vector3(s * 0.55, 0.12, z), Vector3(s * 0.5, 0.6, z)], [0.04], GOLD, 6)
	k.ball(Vector3(0.05, 1.55, 0.85), Vector3(0.55, 0.62, 0.45), Color("8a5a34"))
	for g: Array in [[Vector3(-0.25, 2.12, 0.8), "3f77b8"], [Vector3(0.2, 2.18, 0.9), "5f9d6d"], [Vector3(0.38, 2.0, 0.65), "f0b43a"]]:
		k.box(g[0], Vector3(0.3, 0.26, 0.3), Color(g[1]), Basis(Vector3.UP, g[0].x * 4.0), 0.1)
	k.ball(Vector3(0, 1.28, -0.1), Vector3(0.40, 0.46, 0.36), red)
	k.ring(Vector3(0, 1.12, -0.1), 0.38, 0.05, BLACK, Vector3.UP)
	_head(k, Vector3(0, 1.88, -0.12), 0.20, SNOWY)
	k.ball(Vector3(0, 1.72, -0.28), Vector3(0.19, 0.24, 0.13), SNOWY)
	k.tube([Vector3(0, 2.0, -0.1), Vector3(0, 2.25, -0.05), Vector3(0.14, 2.34, 0.12)], [0.21, 0.12, 0.05], red, 10)
	k.ring(Vector3(0, 2.0, -0.1), 0.19, 0.05, SNOWY, Vector3.UP)
	k.ball(Vector3(0.18, 2.30, 0.17), Vector3(0.07, 0.07, 0.07), SNOWY, Basis(), 8)
	for s: int in [-1, 1]: k.tube([Vector3(s * 0.34, 1.52, -0.12), Vector3(s * 0.44, 1.28, -0.4), Vector3(s * 0.2, 1.3, -0.7)], [0.11, 0.09, 0.07], red, 8)
	for i in 6: _deer(k, Vector3(0.55 if i % 2 == 0 else -0.55, 0, -3.6 - (i / 2) * 2.5), i == 5)
	for s: int in [-1, 1]: k.tube([Vector3(s * 0.2, 1.3, -0.7), Vector3(s * 0.55, 1.35, -4.2), Vector3(s * 0.55, 1.35, -9.2)], [0.018], LEATHER, 5, 0.0)
	out.add_child(k.node(1.6))
	var nose := shine(Color("ff5a48"), bulb(0.10))
	nose.position = Vector3(-0.55, 1.66, -9.9)
	out.add_child(nose)
	for i in 26:
		var spark := shine(Color("ffe9a8"), bulb(0.05 + 0.05 * (i % 3)), 0.8)
		spark.position = Vector3(sin(i * 5.1) * 0.8, 0.4 + sin(i * 2.3) * 0.5, 2.0 + i * 0.75)
		spark.name = "spark%d" % i
		out.add_child(spark)
	return out


## A child of 1.2 m with a lantern on a stick; "leg0" and "leg1" swing. n picks the clothes and the lantern.
static func lantern_child(n: int) -> Node3D:
	var out := Node3D.new()
	var coat := Color(COATS[n % COATS.size()])
	var k := Clay.new()
	k.tube([Vector3(0, 0.42, 0), Vector3(0, 0.62, 0), Vector3(0, 0.86, 0)], [Vector2(0.17, 0.14), Vector2(0.15, 0.12), Vector2(0.10, 0.09)], coat)
	_head(k, Vector3(0, 1.03, 0), 0.115, Color(HAIR[n % HAIR.size()]))
	k.ball(Vector3(0, 1.10, 0.02), Vector3(0.125, 0.09, 0.125), Color(COATS[(n + 3) % COATS.size()]))
	k.ball(Vector3(0, 1.20, 0.02), Vector3(0.035, 0.035, 0.035), SNOWY, Basis(), 8)
	k.ring(Vector3(0, 0.89, 0), 0.09, 0.035, Color(COATS[(n + 5) % COATS.size()]), Vector3.UP)
	k.tube([Vector3(-0.12, 0.80, 0), Vector3(-0.19, 0.62, 0.02), Vector3(-0.17, 0.48, -0.03)], [0.05, 0.045, 0.035], coat, 8)
	k.tube([Vector3(0.12, 0.80, 0), Vector3(0.17, 0.68, -0.14), Vector3(0.13, 0.72, -0.28)], [0.05, 0.045, 0.035], coat, 8)
	k.tube([Vector3(0.13, 0.70, -0.24), Vector3(0.13, 1.08, -0.72)], [0.012], LEATHER, 5)
	k.tube([Vector3(0.13, 1.08, -0.72), Vector3(0.13, 0.94, -0.72)], [0.005], BLACK, 4)
	out.add_child(k.node(1.4))
	for i in 2:
		var leg := Clay.new().tube([Vector3(0, 0, 0), Vector3(0, -0.30, 0)], [0.055, 0.045], Color("37424c"), 7).box(Vector3(0, -0.36, -0.03), Vector3(0.09, 0.10, 0.19), LEATHER, Basis(), 0.5).node(1.4)
		leg.name = "leg%d" % i
		leg.position = Vector3(0.07 if i == 0 else -0.07, 0.42, 0)
		out.add_child(leg)
	var warm: Color = [Color("ffc24a"), Color("ff8a5c"), Color("ffe58a"), Color("8fd8ff"), Color("ff9fc0")][n % 5]
	var glow := shine(warm, bulb(0.115))
	var halo := MeshInstance3D.new()
	halo.mesh = bulb(0.30)
	var soft := ShaderMaterial.new()
	soft.shader = Neon.HALO
	soft.set_shader_parameter("tint", warm)
	halo.material_override = soft
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g: MeshInstance3D in [glow, halo]:
		g.position = Vector3(0.13, 0.84, -0.72)
		out.add_child(g)
	return out


## The rider in the red cloak at the head of the procession.
static func martin() -> Node3D:
	var out := Node3D.new()
	var white := Color("efece4")
	var k := Clay.new()
	k.tube([Vector3(0, 1.20, 0.72), Vector3(0, 1.22, 0), Vector3(0, 1.28, -0.65)], [0.33, 0.32, 0.30], white, 12)
	k.tube([Vector3(0, 1.38, -0.70), Vector3(0, 1.80, -1.05), Vector3(0, 2.02, -1.22)], [Vector2(0.17, 0.26), Vector2(0.13, 0.19), Vector2(0.12, 0.16)], white, 10)
	k.ball(Vector3(0, 1.98, -1.46), Vector3(0.12, 0.14, 0.33), white, Basis(Vector3.RIGHT, -0.5))
	k.ball(Vector3(0, 1.84, -1.68), Vector3(0.10, 0.10, 0.11), Color("cfc6bb"))
	for i in 5: k.ball(Vector3(0, 1.62 + i * 0.12, -0.78 - i * 0.09), Vector3(0.05, 0.12, 0.10), Color("b9ad9c"), Basis(), 8)
	k.tube([Vector3(0, 1.30, 1.0), Vector3(0, 1.10, 1.22), Vector3(0, 0.65, 1.25)], [0.07, 0.10, 0.04], Color("b9ad9c"), 8)
	for s: int in [-1, 1]:
		k.tube([Vector3(s * 0.05, 2.15, -1.22), Vector3(s * 0.07, 2.28, -1.22)], [0.04, 0.012], white, 6)
		k.ball(Vector3(s * 0.11, 2.03, -1.42), Vector3(0.02, 0.03, 0.03), BLACK, Basis(), 7)
		k.tube([Vector3(s * 0.14, 1.78, 0.05), Vector3(s * 0.36, 1.45, -0.22), Vector3(s * 0.36, 1.02, -0.05)], [0.11, 0.09, 0.06], Color("6d5a48"), 8)
		k.box(Vector3(s * 0.36, 0.93, -0.12), Vector3(0.10, 0.11, 0.28), LEATHER, Basis(), 0.5)
		k.tube([Vector3(s * 0.18, 2.22, 0.02), Vector3(s * 0.27, 1.98, -0.18), Vector3(s * 0.08, 1.85, -0.42)], [0.07, 0.06, 0.045], Color("c9a24e"), 8)
	k.box(Vector3(0, 1.56, 0.12), Vector3(0.62, 0.12, 0.7), LEATHER, Basis(), 0.4)
	k.tube([Vector3(0, 1.62, 0.08), Vector3(0, 1.95, 0.06), Vector3(0, 2.28, 0.04)], [Vector2(0.19, 0.15), Vector2(0.17, 0.13), Vector2(0.12, 0.09)], Color("c9a24e"))
	k.tube([Vector3(0, 2.30, 0.12), Vector3(0, 1.98, 0.34), Vector3(0, 1.50, 0.80), Vector3(0, 1.28, 1.02)], [Vector2(0.15, 0.06), Vector2(0.30, 0.09), Vector2(0.46, 0.08), Vector2(0.52, 0.05)], Color("c8322c"), 14)
	_head(k, Vector3(0, 2.46, 0.02), 0.13, Color("7b5230"))
	k.ball(Vector3(0, 2.56, 0.03), Vector3(0.15, 0.10, 0.16), GOLD)
	k.tube([Vector3(0, 2.64, -0.02), Vector3(0, 2.80, 0.08), Vector3(0, 2.72, 0.26)], [Vector2(0.03, 0.04), Vector2(0.04, 0.08), Vector2(0.03, 0.05)], Color("c8322c"), 7)
	out.add_child(k.node(1.6))
	for i in 4:
		var leg := Clay.new().tube([Vector3(0, 0, 0), Vector3(0, -0.45, 0), Vector3(0, -0.92, 0)], [0.12, 0.07, 0.055], white, 8).box(Vector3(0, -1.0, -0.02), Vector3(0.15, 0.14, 0.17), BLACK, Basis(), 0.4).node(1.6)
		leg.name = "leg%d" % i
		leg.position = Vector3(0.17 if i % 2 == 0 else -0.17, 1.06, -0.6 if i < 2 else 0.66)
		out.add_child(leg)
	return out


## A hot-air balloon that looks like a glass of dark beer, 27 m tall with its basket.
static func balloon() -> Node3D:
	var k := Clay.new()
	k.tube([Vector3(0, 7.0, 0), Vector3(0, 8.0, 0), Vector3(0, 14.0, 0), Vector3(0, 21.0, 0)], [4.6, 5.6, 5.9, 6.2], Color("8a4320"), 28, 0.0)
	k.tube([Vector3(0, 6.4, 0), Vector3(0, 7.1, 0)], [4.4, 5.0], Color("d8e4e8"), 28, 0.0)
	for i in 7: k.box(Vector3(sin(i * 0.12 - 0.36) * 6.0, 13.5, -cos(i * 0.12 - 0.36) * 6.0), Vector3(0.75, 9.5, 0.2), Color("b0642c"), Basis(Vector3.UP, 0.36 - i * 0.12), 0.1)
	k.tube([Vector3(0, 20.6, 0), Vector3(0, 21.6, 0), Vector3(0, 22.8, 0)], [6.3, 6.6, 5.2], Color("fff6df"), 28)
	for i in 11:
		var a := i * TAU / 11
		k.ball(Vector3(sin(a) * 5.0, 22.3 + sin(i * 2.7) * 0.5, cos(a) * 5.0), Vector3(1.9, 1.5, 1.9), Color("fff6df"))
	k.ball(Vector3(0, 23.3, 0), Vector3(4.6, 1.5, 4.6), Color("fffaf0"))
	k.ball(Vector3(sin(2.6) * 6.4, 19.3, cos(2.6) * 6.4), Vector3(0.7, 1.7, 0.6), Color("fff6df"))
	k.box(Vector3(0, 0.75, 0), Vector3(1.9, 1.5, 1.9), Color("b98247"), Basis(), 0.12)
	k.box(Vector3(0, 1.5, 0), Vector3(2.05, 0.18, 2.05), LEATHER, Basis(), 0.3)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]: k.tube([Vector3(x * 0.9, 1.5, z * 0.9), Vector3(x * 3.0, 6.6, z * 3.0)], [0.05], LEATHER, 5)
	for s: int in [-1, 1]:
		k.tube([Vector3(s * 0.45, 1.2, -0.1), Vector3(s * 0.45, 2.0, -0.1)], [0.22, 0.14], Color(COATS[s + 1]), 9)
		_head(k, Vector3(s * 0.45, 2.24, -0.1), 0.18, Color(HAIR[s + 1]))
	k.tube([Vector3(0.62, 1.9, -0.15), Vector3(0.95, 2.2, -0.4), Vector3(0.98, 2.62, -0.45)], [0.07, 0.06, 0.05], Color(COATS[2]), 7)
	var out := Node3D.new()
	out.add_child(k.node(2.0))
	var flame := shine(Color("ffb04a"), Clay.new().tube([Vector3(0, 3.4, 0), Vector3(0, 4.3, 0), Vector3(0, 5.7, 0)], [0.25, 0.42, 0.05], Color.WHITE, 8).mesh())
	flame.name = "flame"
	out.add_child(flame)
	return out


static func mammoth() -> Node3D:
	var out := Node3D.new()
	var fur := Color("8a5b3a")
	var dark := Color("6d4329")
	var k := Clay.new()
	k.tube([Vector3(0, 1.75, 1.75), Vector3(0, 1.95, 0.9), Vector3(0, 2.25, -0.2), Vector3(0, 2.30, -1.0)], [Vector2(0.65, 0.65), Vector2(0.95, 0.95), Vector2(1.05, 1.10), Vector2(0.80, 0.85)], fur, 18)
	for i in 14:
		var a := i * TAU / 14
		k.tube([Vector3(sin(a) * 0.82, 1.45, cos(a) * 1.35), Vector3(sin(a) * 0.92, 1.02, cos(a) * 1.45), Vector3(sin(a) * 0.86, 0.66 + 0.08 * (i % 3), cos(a) * 1.40)], [0.24, 0.20, 0.04], dark, 7)
	for x: int in [-1, 1]:
		for z: float in [-0.85, 1.05]:
			k.tube([Vector3(x * 0.52, 1.4, z), Vector3(x * 0.54, 0.7, z), Vector3(x * 0.54, 0.12, z)], [0.36, 0.29, 0.30], dark, 10, 0.4)
			for t in 3: k.ball(Vector3(x * 0.54 + (t - 1) * 0.15, 0.09, z - 0.27), Vector3(0.07, 0.08, 0.06), Color("d9c8a8"), Basis(), 7)
	k.tube([Vector3(0, 2.0, 2.0), Vector3(0, 1.6, 2.35), Vector3(0, 1.15, 2.35)], [0.10, 0.06, 0.10], dark, 7)
	out.add_child(k.node())
	var h := Clay.new()
	h.ball(Vector3(0, 0.25, -0.45), Vector3(0.68, 0.82, 0.70), fur)
	h.ball(Vector3(0, 0.88, -0.35), Vector3(0.44, 0.42, 0.42), dark)
	h.tube([Vector3(0, 0.05, -1.0), Vector3(0, -0.55, -1.28), Vector3(0, -1.10, -1.25), Vector3(0, -1.42, -1.55)], [0.29, 0.21, 0.15, 0.10], fur, 11)
	for s: int in [-1, 1]:
		h.ball(Vector3(s * 0.68, 0.35, -0.15), Vector3(0.10, 0.36, 0.28), dark, Basis(Vector3.UP, s * 0.4))
		h.ball(Vector3(s * 0.42, 0.35, -1.0), Vector3(0.07, 0.09, 0.06), BLACK, Basis(), 8)
		h.tube([Vector3(s * 0.30, -0.12, -0.95), Vector3(s * 0.52, -0.75, -1.45), Vector3(s * 0.62, -0.70, -2.15), Vector3(s * 0.40, -0.10, -2.50)], [0.11, 0.10, 0.075, 0.025], Color("f3ead2"), 9)
	var head := h.node()
	head.name = "head"
	head.position = Vector3(0, 2.35, -1.25)
	out.add_child(head)
	return out


## Someone who has been riding here since 1884. "big", "small" and "crank" turn, the legs follow in Secrets.
static func gentleman() -> Node3D:
	var out := Node3D.new()
	var iron := Color("3a3d49")
	var coat := Color("3b4a6b")
	for w: Array in [["big", 0.70, Vector3(0, 0.70, 0), 20], ["small", 0.20, Vector3(0, 0.20, 0.92), 8]]:
		var c := Clay.new()
		c.ring(Vector3.ZERO, w[1] - 0.02, 0.02, BLACK)
		for i in int(w[3]): c.tube([Vector3.ZERO, Vector3(0, cos(i * TAU / w[3]), sin(i * TAU / w[3])) * (w[1] - 0.03)], [0.005], Color("b8bcc6"), 4, 0.0)
		c.ball(Vector3.ZERO, Vector3(0.06, 0.04, 0.04), GOLD, Basis(), 8)
		if w[0] == "big":
			for s: int in [-1, 1]:
				c.tube([Vector3(s * 0.07, 0, 0), Vector3(s * 0.08, s * 0.15, 0)], [0.012], iron, 6)
				c.box(Vector3(s * 0.13, s * 0.15, 0), Vector3(0.09, 0.03, 0.08), BLACK)
		var wheel := c.node(1.2)
		wheel.name = w[0]
		wheel.position = w[2]
		out.add_child(wheel)
	var k := Clay.new()
	for s: int in [-1, 1]:
		k.tube([Vector3(s * 0.055, 0.70, 0), Vector3(s * 0.045, 1.50, 0.06)], [0.013], iron, 6)
		k.tube([Vector3(s * 0.03, 0.20, 0.92), Vector3(s * 0.02, 0.45, 0.86)], [0.012], iron, 6)
		k.tube([Vector3(0, 1.55, 0.04), Vector3(s * 0.16, 1.57, 0.02), Vector3(s * 0.28, 1.46, 0.10)], [0.012], iron, 6)
		k.tube([Vector3(s * 0.17, 2.08, 0.26), Vector3(s * 0.28, 1.80, 0.24), Vector3(s * 0.28, 1.50, 0.10)], [0.055, 0.045, 0.035], coat, 8)
		k.ball(Vector3(s * 0.28, 1.47, 0.09), Vector3(0.04, 0.04, 0.05), SKIN, Basis(), 8)
		k.tube([Vector3(s * 0.08, 1.74, 0.42), Vector3(s * 0.10, 1.52, 0.56), Vector3(s * 0.10, 1.34, 0.62)], [Vector2(0.08, 0.03), Vector2(0.08, 0.02), Vector2(0.03, 0.015)], coat, 8)
		k.tube([Vector3(0, 2.355, 0.08), Vector3(s * 0.06, 2.345, 0.075), Vector3(s * 0.11, 2.385, 0.10)], [0.022, 0.018, 0.006], Color("6b4a30"), 6)
	k.tube([Vector3(0, 1.52, 0.05), Vector3(0, 1.45, 0.42), Vector3(0, 1.05, 0.76), Vector3(0, 0.44, 0.86)], [0.022], iron, 8)
	k.ball(Vector3(0, 1.62, 0.34), Vector3(0.11, 0.045, 0.17), LEATHER)
	k.tube([Vector3(0, 1.66, 0.36), Vector3(0, 1.90, 0.32), Vector3(0, 2.14, 0.25)], [Vector2(0.14, 0.12), Vector2(0.16, 0.13), Vector2(0.10, 0.08)], coat)
	k.tube([Vector3(0, 1.98, 0.17), Vector3(0, 2.16, 0.17)], [Vector2(0.05, 0.03), Vector2(0.06, 0.03)], SNOWY, 8)
	k.box(Vector3(0, 2.15, 0.135), Vector3(0.13, 0.05, 0.04), Color("c8322c"))
	_head(k, Vector3(0, 2.38, 0.20), 0.125, Color("6b4a30"))
	k.tube([Vector3(0, 2.47, 0.21), Vector3(0, 2.49, 0.21)], [0.21, 0.20], BLACK, 16, 0.1)
	k.tube([Vector3(0, 2.49, 0.21), Vector3(0, 2.62, 0.22), Vector3(0, 2.78, 0.23)], [0.125, 0.12, 0.14], BLACK, 16, 0.1)
	k.ring(Vector3(0, 2.52, 0.21), 0.123, 0.016, Color("c8322c"), Vector3.UP)
	out.add_child(k.node(1.4))
	for i in 2:
		for part: Array in [["thigh", 0.46, 0.075, 0.055, Color("8d8675")], ["shin", 0.46, 0.052, 0.036, SNOWY]]:
			var c := Clay.new().tube([Vector3.ZERO, Vector3(0, -part[1], 0)], [part[2], part[3]], part[4], 8)
			if part[0] == "shin": c.box(Vector3(0, -part[1] - 0.03, -0.06), Vector3(0.085, 0.07, 0.24), BLACK, Basis(), 0.5)
			var leg := c.node(1.2)
			leg.name = "%s%d" % [part[0], i]
			out.add_child(leg)
	return out


static func mustard() -> Node3D:
	var grey := Color("c9c6bd")
	var blue := Color("2f5fa8")
	var k := Clay.new()
	k.tube([Vector3(0, 0, 0), Vector3(0, 0.35, 0), Vector3(0, 1.0, 0), Vector3(0, 1.65, 0), Vector3(0, 1.95, 0)], [0.80, 0.98, 1.05, 0.92, 0.78], grey, 24, 0.0)
	k.ring(Vector3(0, 0.42, 0), 0.99, 0.045, blue, Vector3.UP)
	k.ring(Vector3(0, 1.62, 0), 0.93, 0.045, blue, Vector3.UP)
	k.ring(Vector3(0, 1.95, 0), 0.78, 0.07, grey, Vector3.UP)
	k.ball(Vector3(0, 1.94, 0), Vector3(0.74, 0.16, 0.74), Color("d9a521"))
	for i in 3: k.tube([Vector3(sin(i * 2.4) * 0.74, 1.98, cos(i * 2.4) * 0.74), Vector3(sin(i * 2.4) * 0.90, 1.85, cos(i * 2.4) * 0.90), Vector3(sin(i * 2.4) * 0.97, 1.45 + 0.1 * i, cos(i * 2.4) * 0.97)], [0.10, 0.09, 0.11], Color("d9a521"), 8)
	k.tube([Vector3(0.1, 1.9, 0.1), Vector3(0.42, 2.7, 0.3), Vector3(0.66, 3.35, 0.42)], [0.07, 0.06, 0.05], Color("c79a5e"), 8)
	k.ball(Vector3(0.75, 3.55, 0.47), Vector3(0.17, 0.27, 0.08), Color("c79a5e"), Basis(Vector3.BACK, -0.35))
	for s: int in [-1, 1]:
		k.ball(Vector3(s * 0.27, 1.18, -1.0), Vector3(0.07, 0.11, 0.05), BLACK, Basis(), 9)
		k.ball(Vector3(s * 0.42, 0.98, -0.95), Vector3(0.09, 0.055, 0.04), Color("e59a86"), Basis(), 9)
	k.tube([Vector3(-0.19, 0.98, -1.03), Vector3(0, 0.88, -1.06), Vector3(0.19, 0.98, -1.03)], [0.025], BLACK, 6)
	k.tube([Vector3(0, 0.0, 0), Vector3(0, 0.04, 0)], [1.25, 1.2], Color("a7a196"), 20, 0.1)
	return k.node()


## A garden gnome on a bicycle, 1.3 m with its stone.
static func gnome(n: int) -> Node3D:
	var hat := Color(COATS[n % COATS.size()])
	var coat := Color(COATS[(n + 2) % COATS.size()])
	var frame := Color(COATS[(n + 5) % COATS.size()])
	var k := Clay.new()
	k.ball(Vector3(0, 0.02, 0), Vector3(0.36, 0.16, 0.62), Color("9a968c"))
	for z: float in [-0.33, 0.33]:
		k.ring(Vector3(0, 0.36, z), 0.18, 0.022, BLACK)
		for i in 6: k.tube([Vector3(0, 0.36, z), Vector3(0, 0.36 + cos(i * PI / 3) * 0.17, z + sin(i * PI / 3) * 0.17)], [0.006], Color("c9ccd4"), 4, 0.0)
	for b: Array in [[Vector3(0, 0.36, 0.33), Vector3(0, 0.34, 0.02)], [Vector3(0, 0.34, 0.02), Vector3(0, 0.62, 0.12)], [Vector3(0, 0.34, 0.02), Vector3(0, 0.60, -0.22)], [Vector3(0, 0.58, 0.11), Vector3(0, 0.62, -0.21)], [Vector3(0, 0.36, 0.33), Vector3(0, 0.58, 0.11)], [Vector3(0, 0.36, -0.33), Vector3(0, 0.76, -0.20)]]:
		k.tube(b, [0.018], frame, 7)
	k.tube([Vector3(-0.16, 0.76, -0.14), Vector3(0, 0.78, -0.21), Vector3(0.16, 0.76, -0.14)], [0.014], BLACK, 6)
	k.ball(Vector3(0, 0.66, -0.31), Vector3(0.045, 0.045, 0.05), GOLD, Basis(), 9)
	k.ball(Vector3(0, 0.82, 0.10), Vector3(0.17, 0.20, 0.16), coat)
	k.ring(Vector3(0, 0.76, 0.10), 0.165, 0.022, LEATHER, Vector3.UP)
	for s: int in [-1, 1]:
		k.tube([Vector3(s * 0.14, 0.92, 0.06), Vector3(s * 0.19, 0.82, -0.04), Vector3(s * 0.15, 0.78, -0.14)], [0.05, 0.042, 0.036], coat, 8)
		k.tube([Vector3(s * 0.08, 0.68, 0.06), Vector3(s * 0.11, 0.56, -0.10), Vector3(s * 0.09, 0.40 + s * 0.05, -0.02)], [0.065, 0.05, 0.04], Color("4a5a78"), 8)
		k.box(Vector3(s * 0.09, 0.36 + s * 0.05, -0.05), Vector3(0.08, 0.07, 0.17), LEATHER, Basis(), 0.5)
	k.ball(Vector3(0, 1.08, 0.05), Vector3(0.115, 0.115, 0.115), SKIN)
	k.ball(Vector3(0, 1.06, -0.07), Vector3(0.035, 0.032, 0.035), Color("e8a585"), Basis(), 8)
	k.tube([Vector3(0, 1.05, -0.02), Vector3(0, 0.94, -0.09), Vector3(0, 0.80, -0.09)], [Vector2(0.11, 0.06), Vector2(0.10, 0.05), Vector2(0.02, 0.02)], SNOWY, 9)
	for s: int in [-1, 1]: k.ball(Vector3(s * 0.045, 1.11, -0.055), Vector3(0.014, 0.022, 0.012), BLACK, Basis(), 7)
	k.tube([Vector3(0, 1.12, 0.06), Vector3(0, 1.30, 0.09), Vector3(0, 1.46, 0.17)], [0.135, 0.08, 0.012], hat, 12)
	k.ring(Vector3(0, 1.135, 0.06), 0.128, 0.022, hat.darkened(0.2), Vector3.UP)
	return k.node(1.4)

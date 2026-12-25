class_name Fauna extends RefCounted
## Models of animals for a MultiMesh, facing -z, built from curves like the people. UV: tone, part. shaders/animals.gdshaderinc moves the parts.

enum Part {BODY, HEAD, LEGS_A, LEGS_B, LEFT_WING, RIGHT_WING, FOLDED, TAIL}
## tones: up to three kinds of colouring with 8 tones each. neck, hip: where head and legs turn (height, z). down: how far the head goes to the grass.
## patch: how large spots are (0 none). flap: beats a second.
const KINDS := {
	"pigeon": {tones = ["7f8aa3_5a7f7c_3d4456_e58a7a_1c1a26_4a5268_b9c0d0_f0f0ee", "565e74_4a6d74_2f3444_e58a7a_1c1a26_343a4c_7d869c_f0f0ee", "c3b5a8_a98f80_7c6558_e58a7a_1c1a26_8d7a6c_e4dcd4_f0f0ee"], neck = [0.15, -0.09], hip = 0.09, down = 1.25, flap = 6.5, step = 0.10},
	"gull": {tones = ["f7f7f4_f7f7f4_a9b4c4_f2b52e_1c1a26_2b2c38_f7f7f4_f7f7f4"], neck = [0.2, -0.12], hip = 0.1, down = 0.8, flap = 2.6, step = 0.12},
	"parakeet": {tones = ["7fd13f_8ade48_4fae3a_e0452f_1c1a26_3f8f4a_a9e86a_f0b8c8"], neck = [0.1, -0.1], hip = 0.05, down = 0.5, flap = 7.5, step = 0.1},
	"duck": {tones = ["b9b7b4_2f7a55_7a6b60_f0c12f_1c1a26_3a3440_5b3a2c_f7f7f4", "a98362_9a7450_8a6548_d9913a_1c1a26_5d4433_b48d6a_c9a882"], neck = [0.21, -0.16], hip = 0.12, down = 1.1, flap = 6.0, step = 0.14},
	"goose": {tones = ["9a8268_24222c_7d6852_24222c_0c0b12_24222c_d8cbb8_f7f7f4"], neck = [0.42, -0.24], hip = 0.24, down = 2.05, flap = 3.2, step = 0.26},
	"nile_goose": {tones = ["cfa77c_dbb891_a9764c_e88a86_1c1a26_3d2c2a_e3cba8_7a4128"], neck = [0.38, -0.20], hip = 0.24, down = 1.95, flap = 3.6, step = 0.24},
	"swan": {tones = ["fbfaf5_fbfaf5_f1efe8_ee8433_1c1a26_f1efe8_fbfaf5_1c1a26"], neck = [0.36, -0.38], hip = 0.2, down = 1.0, flap = 2.2, step = 0.3},
	"heron": {tones = ["9fabbd_eef0f2_7d8aa0_f0b43a_1c1a26_343a4c_c9d0dc_2b2c38"], neck = [0.78, -0.14], hip = 0.60, down = 0.75, flap = 2.0, step = 0.4},
	"rabbit": {tones = ["a98b6c_b3977a_a98b6c_8f7356_1c1a26_8f7356_c9b295_f7f4ec"], neck = [0.17, -0.09], hip = 0.13, down = 0.55, flap = 0.0, step = 0.5},
	"cow": {tones = ["f5f2ea_f5f2ea_2a2630_e9b9ac_1c1a26_5a5048_e9b9ac_d9cdb4", "f3ead9_b5663a_a85a30_e9b9ac_1c1a26_5a4636_e9b9ac_d9cdb4", "a8693f_a8693f_93582f_e2b3a0_1c1a26_4a3628_e2b3a0_d9cdb4"], neck = [1.16, -0.72], hip = 0.78, down = 1.05, flap = 0.0, step = 1.1, patch = 1.7},
	"sheep": {tones = ["f3eddd_3a3438_f3eddd_3a3438_0c0b12_3a3438_f3eddd_e6dfcb", "f3eddd_efe4d2_f3eddd_efe4d2_1c1a26_d9cdb8_f3eddd_e6dfcb"], neck = [0.68, -0.36], hip = 0.42, down = 1.0, flap = 0.0, step = 0.6},
	"horse": {tones = ["8a5230_8a5230_8a5230_5f3820_0c0b12_2b2028_2b2028_f3eee2", "c9a06a_c9a06a_c9a06a_a8804e_1c1a26_6b4a34_f3e8cc_f3eee2", "4a3028_4a3028_4a3028_33201c_0c0b12_1c1620_1c1620_f3eee2"], neck = [1.30, -0.66], hip = 0.92, down = 1.45, flap = 0.0, step = 1.3},
	"dog": {tones = ["c9955a_c9955a_a9763f_2a2226_1c1a26_a9763f_f1e2c8_d9483b", "2f2b33_2f2b33_b5743f_2a2226_0c0b12_2f2b33_b5743f_3f77b8", "f3ede0_f3ede0_7a4a2c_2a2226_1c1a26_7a4a2c_f3ede0_3f9f6d"], neck = [0.46, -0.24], hip = 0.34, down = 0.7, flap = 0.0, step = 0.5, patch = 4.2},
	"cat": {tones = ["e0913f_e0913f_c07328_e8a9a0_1c1a26_c07328_f7efe0_f7efe0", "3a3640_3a3640_2b2832_e8a9a0_f0c94a_2b2832_f7efe0_f7efe0", "9a9aa4_9a9aa4_7d7d88_e8a9a0_5f9d4a_7d7d88_f7efe0_f7efe0"], neck = [0.24, -0.08], hip = 0.1, down = 0.25, flap = 0.0, step = 0.3},
}
static var _made := {}
static var _paints := {}


static func figure(what: String) -> ArrayMesh:
	if not _made.has(what):
		var s := Folk.Sewing.new()
		s.sides = 7
		s.steps = 1
		match what:
			"cow", "horse", "sheep", "dog": _four_legs(s, what)
			"rabbit": _rabbit(s)
			"cat": _cat(s)
			_: _bird(s, what)
		_made[what] = s.done()
	return _made[what]


## paint[0]: what one sees, with ink around it; paint[1]: for the shadow.
static func paint(what: String) -> Array:
	if not _paints.has(what):
		var k: Dictionary = KINDS[what]
		var tones := PackedColorArray()
		for v in 3:
			for c: String in (k.tones[v % k.tones.size()] as String).split("_"): tones.append(Color(c))
		var out := []
		for file: String in ["animals", "animals_ink", "animals_shadow"]:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/%s.gdshader" % file)
			m.set_shader_parameter("tones", tones)
			m.set_shader_parameter("neck", Vector2(k.neck[0], k.neck[1]))
			m.set_shader_parameter("hip", k.hip)
			m.set_shader_parameter("down", k.down)
			m.set_shader_parameter("flap", k.flap)
			m.set_shader_parameter("patch_size", k.get("patch", 0.0))
			m.set_shader_parameter("wide", 1.0 if figure(what).get_aabb().size.y > 0.35 else 0.7)
			out.append(m)
		out[0].render_priority = -20
		out[1].render_priority = -21
		(out[0] as ShaderMaterial).next_pass = out[1]
		_paints[what] = [out[0], out[2]]
	return _paints[what]


static func _eyes(s: Folk.Sewing, at: Vector3, r: float) -> void:
	for e: int in [-1, 1]:
		var p := Vector3(at.x * e, at.y, at.z)
		var ring := []
		for i in 6: ring.append(p + Vector3(0, sin(i * TAU / 6.0), cos(i * TAU / 6.0)) * r)
		s.flat(ring, Vector3(e, 0, 0), 4, Part.HEAD)


static func _wing(s: Folk.Sewing, y: float, z: float, long: float, deep: float, tip: int, tone := 2) -> void:
	for e: int in [-1, 1]:
		var part := Part.LEFT_WING if e < 0 else Part.RIGHT_WING
		var a := Vector3(e * 0.02, y, z)
		var pts := [a, a + Vector3(e * long * 0.45, 0, -deep * 0.25), a + Vector3(e * long * 0.45, 0, deep * 0.75), a + Vector3(0, 0, deep)]
		var out := [pts[1], a + Vector3(e * long, 0, deep * 0.35), a + Vector3(e * long * 0.93, 0, deep * 0.72), pts[2]]
		for up: int in [-1, 1]:
			s.flat(pts, Vector3(0, up, 0), tone, part)
			s.flat(out, Vector3(0, up, 0), tip, part)


static func _bird(s: Folk.Sewing, what: String) -> void:
	var b := Part.BODY
	var h := Part.HEAD
	match what:
		"pigeon", "gull", "parakeet", "duck":
			var k: float = {pigeon = 1.0, gull = 1.35, parakeet = 0.95, duck = 1.62}[what]
			var slim := 0.75 if what == "parakeet" else 1.0
			var low: float = {pigeon = 0.055, gull = 0.07, parakeet = 0.03, duck = 0.045}[what]
			var at := func(y: float, z: float) -> Vector3: return Vector3(0, low + y * k, z * k)
			s.loft([at.call(0.075, -0.115), at.call(0.062, -0.03), at.call(0.062, 0.05), at.call(0.075, 0.13)], [0.034 * k * slim, 0.066 * k * slim, 0.058 * k * slim, 0.022 * k * slim], 0, b, 0.7)
			s.loft([at.call(0.080, -0.095), at.call(0.135, -0.118), at.call(0.158, -0.125)], [0.044 * k * slim, 0.031 * k, 0.026 * k], 1, h, 0.0)
			s.ball(at.call(0.165, -0.132), Vector3(0.033, 0.032, 0.037) * k, 1, h)
			if what == "duck":
				s.loft([at.call(0.103, -0.108), at.call(0.112, -0.112)], [0.040 * k, 0.038 * k], 7, h, 0.0)
				s.box(at.call(0.155, -0.188), Vector3(0.034, 0.011, 0.055) * k, 3, h)
			else: s.loft([at.call(0.162, -0.160), at.call(0.156, -0.200 if what != "gull" else -0.215)], [0.012 * k, 0.003], 3, h, 0.0)
			_eyes(s, at.call(0.172, -0.146) + Vector3(0.031 * k, 0, 0), 0.0075 * k)
			var tail := 0.30 if what == "parakeet" else 0.075 if what == "duck" else 0.11
			s.loft([at.call(0.078, 0.10), at.call(0.080, 0.13 + tail)], [Vector2(0.034, 0.010) * k * slim, Vector2(0.024 if what != "parakeet" else 0.008, 0.005) * k], 5 if what != "gull" else 0, Part.TAIL, 0.2)
			for e: int in [-1, 1]:
				s.loft([at.call(0.090, -0.07) + Vector3(e * 0.050 * k * slim, 0, 0), at.call(0.085, 0.04) + Vector3(e * 0.052 * k * slim, 0, 0), at.call(0.085, 0.16) + Vector3(e * 0.014 * k, 0, 0)], [Vector2(0.014, 0.034) * k, Vector2(0.016, 0.040) * k, Vector2(0.006, 0.010) * k], 2, Part.FOLDED, 0.4)
				if what == "pigeon": s.box(at.call(0.082, 0.065) + Vector3(e * 0.062, 0, 0), Vector3(0.012, 0.05, 0.016), 5, Part.FOLDED, Basis(Vector3.RIGHT, 0.4))
				if what != "duck":
					s.box(Vector3(e * 0.022 * k, low * 0.5 + 0.012, 0), Vector3(0.008, low + 0.024, 0.008), 3, Part.LEGS_A if e < 0 else Part.LEGS_B)
					s.box(Vector3(e * 0.022 * k, 0.004, -0.014), Vector3(0.026, 0.006, 0.040), 3, Part.LEGS_A if e < 0 else Part.LEGS_B)
			_wing(s, low + 0.10 * k, -0.06 * k, (0.62 if what == "gull" else 0.33) * k, 0.13 * k, 5 if what in ["gull", "pigeon"] else 2)
		"goose", "nile_goose", "swan":
			var swims := what == "swan"
			var k := 1.55 if swims else 1.0 if what == "goose" else 0.86
			var low := -0.10 if swims else 0.24 * k
			s.loft([Vector3(0, low + 0.20 * k, -0.33 * k), Vector3(0, low + 0.13 * k, -0.16 * k), Vector3(0, low + 0.13 * k, 0.12 * k), Vector3(0, low + 0.20 * k, 0.36 * k)], [0.075 * k, 0.145 * k, 0.140 * k, 0.045 * k], 0, b, 0.7)
			s.ball(Vector3(0, low + 0.14 * k, -0.24 * k), Vector3(0.112, 0.115, 0.12) * k, 6, b)
			s.loft([Vector3(0, low + 0.20 * k, 0.32 * k), Vector3(0, low + 0.22 * k, 0.50 * k)], [Vector2(0.075, 0.03) * k, Vector2(0.05, 0.012) * k], 5, Part.TAIL, 0.2)
			var neck := [Vector3(0, low + 0.19 * k, -0.24 * k), Vector3(0, low + 0.34 * k, -0.33 * k), Vector3(0, low + 0.50 * k, -0.30 * k), Vector3(0, low + 0.62 * k, -0.33 * k)]
			if swims: neck = [Vector3(0, 0.20, -0.36), Vector3(0, 0.40, -0.52), Vector3(0, 0.62, -0.42), Vector3(0, 0.82, -0.40), Vector3(0, 0.88, -0.50)]
			s.steps = 2
			s.loft(neck, [0.075 * k, 0.045 * k, 0.034 * k, 0.034 * k] if not swims else [0.09, 0.062, 0.048, 0.044, 0.046], 1, h, 0.4)
			s.steps = 1
			var head: Vector3 = neck[-1] + Vector3(0, 0.010, -0.025) * k
			s.ball(head, Vector3(0.040, 0.040, 0.058) * k * (0.85 if swims else 1.0), 1, h)
			if what == "goose": s.box(head + Vector3(0, -0.018, 0.012), Vector3(0.086, 0.036, 0.040), 7, h, Basis(Vector3.RIGHT, 0.35))
			if what == "nile_goose": s.ball(head + Vector3(0, 0.008, -0.016), Vector3(0.037, 0.018, 0.022), 7, h)
			s.loft([head + Vector3(0, -0.004, -0.040) * k, head + Vector3(0, -0.018, -0.105) * k], [Vector2(0.022, 0.018) * k, Vector2(0.014, 0.008) * k], 3, h, 0.5)
			_eyes(s, head + Vector3(0.041 * k * (0.85 if swims else 1.0), 0.010 * k, -0.014 * k), 0.0085)
			for e: int in [-1, 1]:
				s.loft([Vector3(e * 0.105 * k, low + 0.18 * k, -0.20 * k), Vector3(e * 0.125 * k, low + 0.18 * k, 0.05 * k), Vector3(e * 0.045 * k, low + 0.22 * k, 0.40 * k)], [Vector2(0.03, 0.075) * k, Vector2(0.035, 0.095) * k, Vector2(0.015, 0.025) * k], 2, Part.FOLDED, 0.5)
				if not swims:
					s.loft([Vector3(e * 0.055, low + 0.06, 0.02), Vector3(e * 0.055, 0.02, 0.0)], [0.016, 0.010], 3, Part.LEGS_A if e < 0 else Part.LEGS_B, 0.0)
					s.box(Vector3(e * 0.055, 0.008, -0.03), Vector3(0.062, 0.012, 0.085), 3, Part.LEGS_A if e < 0 else Part.LEGS_B)
			_wing(s, low + 0.22 * k, -0.16 * k, 0.78 * k, 0.30 * k, 5)
		"heron":
			s.loft([Vector3(0, 0.80, -0.20), Vector3(0, 0.74, -0.02), Vector3(0, 0.66, 0.20), Vector3(0, 0.58, 0.36)], [0.055, 0.105, 0.085, 0.025], 0, b, 0.6)
			s.steps = 2
			s.loft([Vector3(0, 0.79, -0.18), Vector3(0, 0.93, -0.30), Vector3(0, 1.06, -0.18), Vector3(0, 1.20, -0.24)], [0.048, 0.032, 0.026, 0.026], 1, h, 0.4)
			s.steps = 1
			s.ball(Vector3(0, 1.21, -0.265), Vector3(0.030, 0.030, 0.050), 1, h)
			s.loft([Vector3(0, 1.225, -0.25), Vector3(0, 1.225, -0.08)], [Vector2(0.022, 0.012), Vector2(0.004, 0.004)], 7, h, 0.3)
			s.loft([Vector3(0, 1.205, -0.30), Vector3(0, 1.185, -0.47)], [0.016, 0.003], 3, h, 0.0)
			_eyes(s, Vector3(0.031, 1.218, -0.280), 0.008)
			for e: int in [-1, 1]:
				s.loft([Vector3(e * 0.075, 0.78, -0.12), Vector3(e * 0.085, 0.70, 0.08), Vector3(e * 0.02, 0.57, 0.40)], [Vector2(0.025, 0.06), Vector2(0.03, 0.08), Vector2(0.01, 0.02)], 2, Part.FOLDED, 0.4)
				s.loft([Vector3(e * 0.04, 0.68, 0.06), Vector3(e * 0.04, 0.34, 0.10), Vector3(e * 0.04, 0.01, 0.04)], [0.020, 0.011, 0.009], 3, Part.LEGS_A if e < 0 else Part.LEGS_B, 0.0)
				s.box(Vector3(e * 0.04, 0.008, -0.01), Vector3(0.05, 0.010, 0.11), 3, Part.LEGS_A if e < 0 else Part.LEGS_B)
			_wing(s, 0.78, -0.12, 0.85, 0.34, 5)


static func _rabbit(s: Folk.Sewing) -> void:
	s.loft([Vector3(0, 0.13, -0.11), Vector3(0, 0.12, -0.02), Vector3(0, 0.12, 0.10), Vector3(0, 0.09, 0.17)], [0.05, 0.070, 0.085, 0.045], 0, 0, 0.7)
	s.ball(Vector3(0, 0.12, 0.215), Vector3(0.032, 0.032, 0.032), 7, Part.TAIL)
	s.ball(Vector3(0, 0.205, -0.145), Vector3(0.042, 0.042, 0.055), 1, 1)
	s.ball(Vector3(0, 0.190, -0.190), Vector3(0.026, 0.024, 0.024), 6, 1)
	_eyes(s, Vector3(0.042, 0.215, -0.160), 0.009)
	for e: int in [-1, 1]:
		s.loft([Vector3(e * 0.018, 0.235, -0.125), Vector3(e * 0.032, 0.30, -0.10), Vector3(e * 0.036, 0.36, -0.085)], [Vector2(0.016, 0.010), Vector2(0.021, 0.010), Vector2(0.007, 0.006)], 3, 1, 0.6)
		s.loft([Vector3(e * 0.035, 0.09, -0.08), Vector3(e * 0.035, 0.012, -0.10)], [0.020, 0.016], 0, Part.LEGS_A, 0.4)
		s.ball(Vector3(e * 0.062, 0.075, 0.10), Vector3(0.034, 0.055, 0.062), 0, Part.LEGS_B)
		s.box(Vector3(e * 0.062, 0.013, 0.06), Vector3(0.034, 0.024, 0.12), 0, Part.LEGS_B)


static func _cat(s: Folk.Sewing) -> void:                   # sits
	s.loft([Vector3(0, 0.02, 0.05), Vector3(0, 0.10, 0.04), Vector3(0, 0.20, -0.02), Vector3(0, 0.27, -0.06)], [Vector2(0.085, 0.10), Vector2(0.085, 0.095), Vector2(0.060, 0.062), Vector2(0.040, 0.042)], 0, 0, 0.5)
	s.ball(Vector3(0, 0.315, -0.085), Vector3(0.055, 0.047, 0.050), 1, 1)
	s.ball(Vector3(0, 0.298, -0.125), Vector3(0.024, 0.017, 0.018), 6, 1)
	for e: int in [-1, 1]:
		s.loft([Vector3(e * 0.032, 0.350, -0.080), Vector3(e * 0.040, 0.395, -0.075)], [Vector2(0.018, 0.010), Vector2(0.003, 0.003)], 5, 1, 0.0)
		var eye := []
		for i in 6: eye.append(Vector3(e * 0.022 + cos(i * TAU / 6.0) * 0.009, 0.322 + sin(i * TAU / 6.0) * 0.011, -0.136))
		s.flat(eye, Vector3(0, 0, -1), 4, 1)
		s.loft([Vector3(e * 0.030, 0.19, -0.070), Vector3(e * 0.030, 0.015, -0.095)], [0.024, 0.020], 0, 0, 0.5)
		s.ball(Vector3(e * 0.075, 0.045, 0.02), Vector3(0.035, 0.045, 0.070), 0, 0)
	s.steps = 2
	s.loft([Vector3(0, 0.03, 0.13), Vector3(0.05, 0.00, 0.20), Vector3(0.06, -0.14, 0.21), Vector3(0.05, -0.26, 0.18)], [0.024, 0.022, 0.020, 0.012], 2, Part.TAIL, 0.6)


static func _four_legs(s: Folk.Sewing, what: String) -> void:
	var b := Part.BODY
	var h := Part.HEAD
	match what:
		"cow":
			s.sides = 9
			s.loft([Vector3(0, 1.12, -0.82), Vector3(0, 1.00, -0.52), Vector3(0, 0.98, 0.10), Vector3(0, 1.05, 0.62), Vector3(0, 1.14, 0.82)], [Vector2(0.17, 0.20), Vector2(0.29, 0.36), Vector2(0.34, 0.37), Vector2(0.30, 0.31), Vector2(0.15, 0.17)], 0, b, 0.6)
			s.sides = 7
			s.ball(Vector3(0, 0.66, 0.50), Vector3(0.14, 0.12, 0.17), 6, b)
			s.loft([Vector3(0, 1.16, -0.70), Vector3(0, 1.30, -0.98), Vector3(0, 1.36, -1.12)], [Vector2(0.16, 0.23), Vector2(0.12, 0.17), Vector2(0.11, 0.13)], 0, h, 0.0)
			s.loft([Vector3(0, 1.42, -1.08), Vector3(0, 1.33, -1.28), Vector3(0, 1.18, -1.50)], [Vector2(0.125, 0.13), Vector2(0.115, 0.12), Vector2(0.085, 0.075)], 0, h, 0.6)
			s.loft([Vector3(0, 1.20, -1.46), Vector3(0, 1.13, -1.56)], [Vector2(0.092, 0.080), Vector2(0.085, 0.070)], 3, h, 0.5)
			_eyes(s, Vector3(0.126, 1.38, -1.24), 0.025)
			for e: int in [-1, 1]:
				s.loft([Vector3(e * 0.11, 1.45, -1.06), Vector3(e * 0.29, 1.42, -1.03)], [Vector2(0.05, 0.05), Vector2(0.03, 0.02)], 5, h, 0.4)
				s.loft([Vector3(e * 0.075, 1.50, -1.08), Vector3(e * 0.14, 1.60, -1.10)], [0.022, 0.006], 7, h, 0.0)
				for z: float in [-0.56, 0.62]:
					s.loft([Vector3(e * 0.19, 0.86, z), Vector3(e * 0.19, 0.44, z + (0.0 if z < 0 else 0.05)), Vector3(e * 0.19, 0.10, z)], [Vector2(0.10, 0.13), 0.062, 0.050], 0, Part.LEGS_A if (e < 0) == (z < 0) else Part.LEGS_B, 0.0)
					s.loft([Vector3(e * 0.19, 0.11, z), Vector3(e * 0.19, 0.01, z - 0.02)], [0.060, 0.070], 4, Part.LEGS_A if (e < 0) == (z < 0) else Part.LEGS_B, 0.0)
			s.loft([Vector3(0, 1.24, 0.86), Vector3(0, 1.00, 0.96), Vector3(0, 0.62, 0.94)], [0.03, 0.018, 0.018], 0, Part.TAIL, 0.0)
			s.loft([Vector3(0, 0.66, 0.94), Vector3(0, 0.50, 0.94)], [0.045, 0.03], 5, Part.TAIL, 0.5)
		"horse":
			s.sides = 9
			s.loft([Vector3(0, 1.22, -0.74), Vector3(0, 1.17, -0.48), Vector3(0, 1.16, 0.05), Vector3(0, 1.24, 0.52), Vector3(0, 1.24, 0.76)], [Vector2(0.14, 0.17), Vector2(0.23, 0.28), Vector2(0.25, 0.27), Vector2(0.24, 0.26), Vector2(0.13, 0.15)], 0, b, 0.6)
			s.sides = 7
			s.loft([Vector3(0, 1.24, -0.62), Vector3(0, 1.52, -0.86), Vector3(0, 1.78, -1.02)], [Vector2(0.14, 0.23), Vector2(0.10, 0.17), Vector2(0.08, 0.12)], 0, h, 0.0)
			s.loft([Vector3(0, 1.84, -1.00), Vector3(0, 1.72, -1.20), Vector3(0, 1.54, -1.40)], [Vector2(0.090, 0.115), Vector2(0.080, 0.100), Vector2(0.058, 0.062)], 1, h, 0.6)
			s.loft([Vector3(0, 1.57, -1.37), Vector3(0, 1.49, -1.45)], [0.062, 0.056], 3, h, 0.5)
			s.flat([Vector3(-0.022, 1.80, -1.170), Vector3(0.022, 1.80, -1.170), Vector3(0.018, 1.66, -1.325), Vector3(-0.018, 1.66, -1.325)], Vector3(0, 0.75, -0.6), 7, h)
			_eyes(s, Vector3(0.090, 1.79, -1.13), 0.022)
			for e: int in [-1, 1]:
				s.loft([Vector3(e * 0.05, 1.90, -0.98), Vector3(e * 0.06, 2.03, -0.99)], [0.028, 0.006], 0, h, 0.0)
				for z: float in [-0.50, 0.58]:
					s.loft([Vector3(e * 0.15, 1.04, z), Vector3(e * 0.15, 0.56, z + (0.0 if z < 0 else 0.06)), Vector3(e * 0.15, 0.12, z)], [Vector2(0.085, 0.13), 0.052, 0.040], 0, Part.LEGS_A if (e < 0) == (z < 0) else Part.LEGS_B, 0.0)
					s.loft([Vector3(e * 0.15, 0.13, z), Vector3(e * 0.15, 0.01, z - 0.02)], [0.050, 0.065], 4, Part.LEGS_A if (e < 0) == (z < 0) else Part.LEGS_B, 0.0)
			s.loft([Vector3(0, 1.92, -0.96), Vector3(0, 1.74, -0.82), Vector3(0, 1.45, -0.60)], [Vector2(0.03, 0.08), Vector2(0.035, 0.10), Vector2(0.025, 0.07)], 5, h, 0.5)
			s.loft([Vector3(0, 1.34, 0.80), Vector3(0, 1.10, 0.95), Vector3(0, 0.62, 0.94)], [0.045, 0.075, 0.03], 6, Part.TAIL, 0.5)
		"sheep":
			for p: Array in [[0, 0.60, -0.22, 0.24], [0, 0.62, 0.02, 0.27], [0, 0.60, 0.26, 0.25], [-0.13, 0.56, -0.10, 0.19], [0.13, 0.56, -0.10, 0.19], [-0.13, 0.55, 0.20, 0.20], [0.13, 0.55, 0.20, 0.20]]: s.ball(Vector3(p[0], p[1], p[2]), Vector3.ONE * float(p[3]), 0, b)
			s.loft([Vector3(0, 0.70, -0.34), Vector3(0, 0.80, -0.46)], [0.13, 0.10], 0, h, 0.5)
			s.loft([Vector3(0, 0.84, -0.44), Vector3(0, 0.77, -0.58), Vector3(0, 0.68, -0.68)], [Vector2(0.072, 0.08), Vector2(0.065, 0.07), Vector2(0.045, 0.042)], 1, h, 0.6)
			s.ball(Vector3(0, 0.90, -0.44), Vector3(0.075, 0.05, 0.07), 0, h)
			_eyes(s, Vector3(0.070, 0.82, -0.54), 0.014)
			for e: int in [-1, 1]:
				s.loft([Vector3(e * 0.065, 0.86, -0.45), Vector3(e * 0.165, 0.82, -0.44)], [Vector2(0.03, 0.03), Vector2(0.012, 0.012)], 1, h, 0.4)
				for z: float in [-0.24, 0.27]: s.loft([Vector3(e * 0.11, 0.46, z), Vector3(e * 0.11, 0.01, z)], [0.045, 0.034], 5, Part.LEGS_A if (e < 0) == (z < 0) else Part.LEGS_B, 0.0)
			s.ball(Vector3(0, 0.60, 0.50), Vector3(0.05, 0.08, 0.05), 0, Part.TAIL)
		"dog":
			s.loft([Vector3(0, 0.40, -0.28), Vector3(0, 0.37, -0.14), Vector3(0, 0.40, 0.12), Vector3(0, 0.41, 0.26)], [Vector2(0.075, 0.09), Vector2(0.105, 0.125), Vector2(0.085, 0.090), Vector2(0.065, 0.075)], 0, b, 0.7)
			s.loft([Vector3(0, 0.43, -0.24), Vector3(0, 0.55, -0.33)], [0.075, 0.062], 0, h, 0.0)
			s.loft([Vector3(0, 0.485, -0.27), Vector3(0, 0.510, -0.292)], [0.076, 0.073], 7, h, 0.0)
			s.ball(Vector3(0, 0.605, -0.355), Vector3(0.072, 0.068, 0.078), 1, h)
			s.loft([Vector3(0, 0.590, -0.40), Vector3(0, 0.575, -0.50)], [Vector2(0.042, 0.038), Vector2(0.032, 0.026)], 6, h, 0.5)
			s.ball(Vector3(0, 0.592, -0.512), Vector3(0.017, 0.014, 0.012), 4, h)
			for e: int in [-1, 1]:
				var eye := []
				for i in 6: eye.append(Vector3(e * 0.034 + cos(i * TAU / 6.0) * 0.010, 0.628 + sin(i * TAU / 6.0) * 0.012, -0.434))
				s.flat(eye, Vector3(e * 0.3, 0.1, -1), 4, h)
				s.loft([Vector3(e * 0.055, 0.660, -0.34), Vector3(e * 0.092, 0.610, -0.33), Vector3(e * 0.092, 0.545, -0.34)], [Vector2(0.014, 0.030), Vector2(0.014, 0.036), Vector2(0.008, 0.018)], 5, h, 0.4)
				for z: float in [-0.20, 0.21]:
					s.loft([Vector3(e * 0.062, 0.38, z), Vector3(e * 0.062, 0.20, z + (0.0 if z < 0 else 0.03)), Vector3(e * 0.062, 0.015, z)], [Vector2(0.040, 0.055), 0.027, 0.024], 0, Part.LEGS_A if (e < 0) == (z < 0) else Part.LEGS_B, 0.0)
					s.box(Vector3(e * 0.062, 0.018, z - 0.015), Vector3(0.050, 0.034, 0.075), 6, Part.LEGS_A if (e < 0) == (z < 0) else Part.LEGS_B)
			s.loft([Vector3(0, 0.46, 0.29), Vector3(0, 0.58, 0.40), Vector3(0, 0.72, 0.40)], [0.026, 0.028, 0.008], 5, Part.TAIL, 0.4)

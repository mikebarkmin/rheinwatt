class_name RiderKit
## The riders: what their sculpted parts look like, which of them move together, and where they bend.
## tools/import_rider.gd turns the parts of art/riders/ into one mesh per group, models/RIDER_GROUP.res.

## Joints are (forward, up, right) in metres, for the right side. The parts are sculpted in one pose:
## hands on the road bike's hoods and both feet forward.
const HIP := Vector3(-0.165, 1.0, 0.085)
const ANKLE_X := 0.118
const THIGH := 0.45
const SHIN := 0.44
const UPPER := 0.31
const FORE := 0.27
const WRIST := Vector3(-0.098, 0.034, 0.010)      # from the grip
const REST_GRIP := Vector3(0.598, 0.930, 0.200)
const REST_ANKLE := Vector2(0.06254, 0.39442)
const HEAD := Vector2(0.325, 1.655)
const TIE := Vector3(0, -0.014, 0.150)            # ponytail, from the head
const LEG_POLE := Vector2(1, 0.25)

const KIT := {
	"body": {
		"jersey_white": "white", "jersey_stripe": "red", "jersey_blue": "blue", "jersey_hem": "blue", "sleeve_bands": "white",
		"jersey_seams": "piping", "collar": "navy", "neck": "skin",
	},
	"limbs": {
		"shorts": "shorts", "shorts_bands": "red", "legs": "skin", "socks": "white", "sock_red": "red_line", "sock_blue": "blue_line",
		"arms": "skin", "watch_strap": "black", "watch_case": "black", "watch_face": "screen",
	},
	"head": {
		"head": "skin", "hair": "hair", "helmet": "shell", "helmet_red": "shell_red", "helmet_blue": "shell_blue",
		"helmet_liner": "liner", "helmet_straps": "strap", "eye_white": "eye_white", "eye_shade": "eye_shade", "eye_iris": "iris",
		"eye_iris_mid": "iris_mid", "eye_iris_light": "iris_light", "eye_iris_glow": "iris_glow", "eye_pupil": "pupil", "eye_glint": "eye_white",
		"lashes": "lash", "eye_crease": "crease", "brows": "brow", "blush": "blush", "mouth": "mouth", "lip": "crease",
	},
	"hand": {
		"hand_skin": "skin", "glove": "red", "glove_hems": "hem", "glove_pad": "white", "glove_strap": "black", "glove_logo": "red_line",
	},
	"shoe": {"shoe": "shoe", "shoe_sole": "black", "shoe_straps": "red", "shoe_dial": "black"},
	"tail": {"ponytail": "hair", "hair_tie": "red"},
}

const RIDERS := {
	"woman": {
		"name": "Woman, ponytail", "prefix": "", "shoulder": Vector3(0.170, 1.385, 0.150), "tail": true,
		"skin": Color("f7c39f"), "blush": Color("f4aa92"), "hair": Color("4a3478"), "brow": Color("3a2a5c"), "crease": Color("d98f78"),
		"iris": Color("152a7c"), "iris_mid": Color("2457cf"), "iris_light": Color("4a9cff"), "iris_glow": Color("a5dcff"),
	},
	"man": {
		"name": "Man, short hair", "prefix": "man_", "shoulder": Vector3(0.170, 1.385, 0.166), "tail": false,
		"skin": Color("eab38c"), "blush": Color("e6ab86"), "hair": Color("7a4526"), "brow": Color("4a2f20"), "crease": Color("c47d5c"),
		"iris": Color("0c4f78"), "iris_mid": Color("1590c8"), "iris_light": Color("52d0ee"), "iris_glow": Color("c2f6ff"),
	},
}

const SKIN_SHADE := Vector3(0.80, 0.55, 0.60)
const HAIR_SHADE := Vector3(0.52, 0.45, 0.80)
## Look -> [colour, outline in pixels, gloss]. Skin, hair and eye colours come from the rider.
const LOOKS := {
	"white": [Color("ffffff"), 1.6, 0.0], "red": [Color("ff3b4e"), 1.4, 0.0], "blue": [Color("2f6bff"), 1.6, 0.0],
	"navy": [Color("1c3fae"), 1.4, 0.0], "piping": [Color("171f4a"), 0.0, 0.0], "shorts": [Color("26305e"), 1.8, 0.0],
	"red_line": [Color("ff3b4e"), 0.0, 0.0], "blue_line": [Color("2f6bff"), 0.0, 0.0], "hem": [Color("c9213a"), 0.8, 0.0],
	"black": [Color("23273a"), 1.3, 0.0], "screen": [Color("8fe3c0"), 0.0, 0.0], "shoe": [Color("ffffff"), 1.8, 0.5],
	"shell": [Color("ffffff"), 1.8, 0.5], "shell_red": [Color("ff3b4e"), 1.4, 0.5], "shell_blue": [Color("2f6bff"), 1.8, 0.5],
	"liner": [Color("171329"), 0.0, 0.0], "strap": [Color("23273a"), 0.5, 0.0],
	"eye_white": [Color("ffffff"), 0.0, 0.0], "pupil": [Color("0d1236"), 0.0, 0.0], "lash": [Color("1b1436"), 0.0, 0.0], "mouth": [Color("9c3f48"), 0.0, 0.0],
	"skin": [Color.WHITE, 1.8, 0.0], "blush": [Color.WHITE, 0.0, 0.0], "hair": [Color.WHITE, 1.5, 0.5], "brow": [Color.WHITE, 0.0, 0.0],
	"iris": [Color.WHITE, 0.0, 0.0], "iris_light": [Color.WHITE, 0.0, 0.0],
	"iris_mid": [Color.WHITE, 0.0, 0.0], "iris_glow": [Color.WHITE, 0.0, 0.0], "crease": [Color.WHITE, 0.0, 0.0], "eye_shade": [Color("cfd3ee"), 0.0, 0.0],
}


## Two-bone IK: where the elbow or knee goes.
static func joint(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a
	var len := minf(d.length(), l1 + l2 - 0.001)
	var u := d.normalized()
	var k := (l1 * l1 - l2 * l2 + len * len) / (2 * len)
	return a + u * k + (pole - u * pole.dot(u)).normalized() * sqrt(maxf(l1 * l1 - k * k, 0))


## A bone from a to b: y runs along it, -z is its front.
static func bone(a: Vector3, b: Vector3, front: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var z := -(front - y * front.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), a)


static func P(f: float, y: float, x := 0.0) -> Vector3:
	return Vector3(x, y, -f)


## [upper arm, forearm] on side s (1 = right) with the hand on a grip.
static func arm(who: String, s: int, grip: Vector3) -> Array[Transform3D]:
	var sh: Vector3 = RIDERS[who].shoulder
	var shoulder := P(sh.x, sh.y, s * sh.z)
	var wrist := P(grip.x + WRIST.x, grip.y + WRIST.y, s * (grip.z + WRIST.z))
	var elbow := joint(shoulder, wrist, UPPER, FORE, Vector3(s * 0.75, -0.6, 0.35))
	return [bone(shoulder, elbow, P(0, 1)), bone(elbow, wrist, P(0, 1))]


## [thigh, shin] on side s with the ankle at (forward, up).
static func leg(s: int, ankle: Vector2) -> Array[Transform3D]:
	var hip := P(HIP.x, HIP.y, s * HIP.z)
	var foot := P(ankle.x, ankle.y, s * ANKLE_X)
	var knee := joint(hip, foot, THIGH, SHIN, P(LEG_POLE.x, LEG_POLE.y))
	return [bone(hip, knee, P(1, 0.4)), bone(knee, foot, P(1, 0.4))]


## The bones as sculpted: trunk, then thigh, shin, upper arm and forearm on the left, then on the right.
static func rest(who: String) -> Array[Transform3D]:
	var out: Array[Transform3D] = [Transform3D.IDENTITY]
	for s in [-1, 1]:
		out.append_array(leg(s, REST_ANKLE))
		out.append_array(arm(who, s, REST_GRIP))
	return out


## One group of a rider as a node, ready to draw.
static func build(who: String, group: String, parent: Node3D) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.name = group
	i.mesh = load("res://models/%s%s_%s.res" % [Cyclist.folder, who, group])
	for s in i.mesh.get_surface_count():
		var kind: String = i.mesh.surface_get_name(s)
		var look: Array = LOOKS[kind]
		var m := Cyclist.cel(RIDERS[who].get(kind, look[0]), 0.35 if look[1] > 0.0 else 0.0, look[1])
		m.set_shader_parameter("gloss", look[2])
		if kind in ["skin", "blush", "crease"]: m.set_shader_parameter("shade", SKIN_SHADE)
		elif kind == "hair": m.set_shader_parameter("shade", HAIR_SHADE)
		# bending meshes keep their plain normals: the skeleton doesn't turn the extra ones
		if m.next_pass:
			m.next_pass.set_shader_parameter("welded", group not in ["body", "limbs"])
			m.next_pass.set_shader_parameter("behind", 0.005)
		i.set_surface_override_material(s, m)
	parent.add_child(i)
	return i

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

## The parts of a rider that are always the same.
const KIT := {
	"head": {
		"head": "skin", "hair": "hair", "eye_white": "eye_white", "eye_shade": "eye_shade", "eye_iris": "iris",
		"eye_iris_mid": "iris_mid", "eye_iris_light": "iris_light", "eye_iris_glow": "iris_glow", "eye_pupil": "pupil", "eye_glint": "eye_white",
		"lashes": "lash", "eye_crease": "crease", "brows": "brow", "blush": "blush", "mouth": "mouth", "lip": "crease",
	},
	"straps": {"helmet_straps": "strap"},
	"tail": {"ponytail": "hair", "hair_tie": "tie"},
}
const WATCH := {"watch_strap": "black", "watch_case": "black", "watch_face": "screen"}

## What can be worn: slot -> model -> its parts. The first model of every slot is the team kit.
## "arms" are the parts of a jersey that first person shows too. "straps": the head wears the helmet's straps.
## The other clothes than the team kit's are made by art/riders/wardrobe.py.
const SLOTS := {"helmet": "Helmet", "jersey": "Jersey", "bibs": "Bibs", "gloves": "Gloves", "shoes": "Shoes"}
const WEAR := {
	"helmet": {
		"vented": {"name": "Road, vented", "straps": true, "parts": {
			"helmet": "shell", "helmet_red": "shell_red", "helmet_blue": "shell_blue", "helmet_liner": "liner"}},
		"aero": {"name": "Aero", "straps": true, "parts": {
			"helmet_aero": "shell", "helmet_aero_stripe": "shell_red", "helmet_aero_side": "shell_blue", "helmet_aero_liner": "liner"}},
		"urban": {"name": "City, round", "straps": true, "parts": {
			"helmet_urban": "shell", "helmet_urban_rim": "shell_blue", "helmet_urban_peak": "shell_red", "helmet_urban_liner": "liner"}},
		"trail": {"name": "Trail, with visor", "straps": true, "parts": {
			"helmet_trail": "shell", "helmet_trail_low": "shell_blue", "helmet_trail_visor": "shell_red", "helmet_trail_liner": "liner"}},
		"cap": {"name": "Cycling cap", "straps": false, "parts": {
			"helmet_cap": "white", "helmet_cap_ribbon": "red_line", "helmet_cap_band": "blue", "helmet_cap_peak": "white"}},
	},
	"jersey": {
		"short": {"name": "Short sleeves", "parts": {
			"jersey_white": "white", "jersey_stripe": "red", "jersey_blue": "blue", "jersey_hem": "blue", "sleeve_bands": "white",
			"jersey_seams": "piping", "collar": "navy", "neck": "skin"},
			"arms": {"arms": "skin"}},
		"long": {"name": "Long sleeves", "parts": {
			"jersey_long": "cloth", "jersey_seams": "piping", "collar": "navy", "neck": "skin"},
			"arms": {"sleeves_long": "sleeve", "cuffs_long": "white", "wrists_long": "skin"}},
		"loose": {"name": "Loose gravel shirt", "parts": {
			"jersey_loose": "cloth", "collar_loose": "navy", "neck": "skin"},
			"arms": {"arms": "skin"}},
		"vest": {"name": "Wind vest over jersey", "parts": {
			"jersey_vest": "white", "jersey_vest_edge": "red", "jersey_vest_strip": "red", "jersey_vest_zip": "piping", "jersey_vest_sleeves": "blue", "jersey_hem": "blue",
			"sleeve_bands": "white", "collar_vest": "white", "neck": "skin"},
			"arms": {"arms": "skin"}},
	},
	"bibs": {
		"shorts": {"name": "Race shorts", "parts": {
			"shorts": "shorts", "shorts_bands": "red", "legs": "skin", "socks": "white", "sock_red": "sock_trim", "sock_blue": "sock_second"}},
		"knee": {"name": "Below the knee", "parts": {
			"bibs_knee": "shorts", "bibs_knee_band": "red", "legs_knee": "skin", "socks": "white", "sock_red": "sock_trim", "sock_blue": "sock_second"}},
		"tights": {"name": "Long tights", "parts": {
			"bibs_tights": "shorts", "bibs_tights_stripe": "red", "socks_tights": "white"}},
		"loose": {"name": "Loose gravel shorts", "parts": {
			"bibs_loose": "shorts", "bibs_loose_pocket": "shorts_dark", "bibs_loose_hem": "red", "legs": "skin", "socks": "white", "sock_red": "sock_trim", "sock_blue": "sock_second"}},
	},
	"gloves": {
		"short": {"name": "Short fingers", "parts": {
			"hand_skin": "skin", "glove": "red", "glove_hems": "hem", "glove_pad": "white", "glove_strap": "black", "glove_logo": "red_line"}},
		"long": {"name": "Long fingers", "parts": {
			"glove_long": "red", "glove_long_pads": "hem", "glove_pad": "white", "glove_long_cuff": "black", "glove_logo": "red_line"}},
		"winter": {"name": "Winter, padded", "parts": {
			"glove_winter": "red", "glove_winter_panel": "white", "glove_winter_cuff": "black"}},
		"none": {"name": "No gloves", "parts": {"hand_bare": "skin"}},
	},
	"shoes": {
		"road": {"name": "Road, dial", "parts": {"shoe": "shoe", "shoe_sole": "black", "shoe_straps": "red", "shoe_dial": "black"}},
		"lace": {"name": "Lace-up", "parts": {"shoe_lace": "shoe", "shoe_lace_caps": "red", "shoe_lace_laces": "lace", "sole_lace": "black"}},
		"high": {"name": "High gravel boot", "parts": {"shoe_high": "shoe", "shoe_high_straps": "red", "shoe_high_collar": "black", "sole_high": "black"}},
		"cover": {"name": "Rain overshoe", "parts": {"shoe_over": "shoe", "shoe_over_flash": "red", "shoe_over_zip": "black", "shoe_sole": "black"}},
	},
}

## Colours of a slot: which looks take the first, second and third colour, and how dark. Left out: as in the team kit.
const TINTS := {
	"helmet": {"shell": [0, 1.0], "shell_blue": [1, 1.0], "shell_red": [2, 1.0], "white": [0, 1.0], "blue": [1, 1.0], "red_line": [2, 1.0]},
	"jersey": {"white": [0, 1.0], "blue": [1, 1.0], "navy": [1, 0.62], "sleeve": [1, 1.0], "red": [2, 1.0]},
	"bibs": {"shorts": [0, 1.0], "shorts_dark": [0, 0.84], "red": [1, 1.0], "white": [2, 1.0]},
	"gloves": {"red": [0, 1.0], "hem": [0, 0.75], "red_line": [0, 1.0], "white": [1, 1.0]},
	"shoes": {"shoe": [0, 1.0], "red": [1, 1.0]},
}
const COLOURS := {
	"helmet": ["Shell", "Tail", "Stripe"], "jersey": ["Body", "Sleeves", "Stripe"], "bibs": ["Cloth", "Details", "Socks"],
	"gloves": ["Glove", "Back"], "shoes": ["Shoe", "Straps"],
}
## The colours each slot has without a choice.
const TEAM := {
	"helmet": ["ffffff", "2f6bff", "ff3b4e"], "jersey": ["ffffff", "2f6bff", "ff3b4e"], "bibs": ["26305e", "ff3b4e", "ffffff"],
	"gloves": ["ff3b4e", "ffffff"], "shoes": ["ffffff", "ff3b4e"],
}
const PALETTE := ["ffffff", "b9c1d6", "3a4058", "26305e", "2f6bff", "35b8ee", "1fae9b", "4fbf4a", "b6dc3c", "ffd23e", "ff8a2b", "ff3b4e", "b8264c", "ff8fc0", "8a5cf0", "a77b5a"]
const PATTERNS := {"stripe": "Chest stripe", "plain": "Plain", "hoops": "Hoops", "halves": "Two halves", "sash": "Sash", "dots": "Dots"}

const RIDERS := {
	"woman": {
		"name": "Woman, ponytail", "prefix": "", "shoulder": Vector3(0.170, 1.385, 0.150), "tail": true, "sleeves": 166.0,
		"skin": Color("f7c39f"), "blush": Color("f4aa92"), "hair": Color("4a3478"), "brow": Color("3a2a5c"), "crease": Color("d98f78"),
		"iris": Color("152a7c"), "iris_mid": Color("2457cf"), "iris_light": Color("4a9cff"), "iris_glow": Color("a5dcff"),
	},
	"man": {
		"name": "Man, short hair", "prefix": "man_", "shoulder": Vector3(0.170, 1.385, 0.166), "tail": false, "sleeves": 186.0,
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
	"cloth": [Color("ffffff"), 1.6, 0.0], "sleeve": [Color("2f6bff"), 1.6, 0.0], "shorts_dark": [Color("202950"), 1.0, 0.0],
	"sock_trim": [Color("ff3b4e"), 0.0, 0.0], "sock_second": [Color("2f6bff"), 0.0, 0.0], "tie": [Color("ff3b4e"), 1.4, 0.0], "lace": [Color("3a4058"), 0.0, 0.0],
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


## A complete outfit from whatever was stored: unknown or missing choices become the team kit's.
## slot -> {"model": ..., "colors": [html or "" for the team's]}, and "pattern" for the jersey.
static func outfit(from: Variant = {}) -> Dictionary:
	var given: Dictionary = from if from is Dictionary else {}
	var out := {}
	for slot: String in WEAR:
		var want: Dictionary = given[slot] if given.get(slot) is Dictionary else {}
		var model: String = str(want.get("model", ""))
		if not WEAR[slot].has(model): model = WEAR[slot].keys()[0]
		var colours: Array = want.colors if want.get("colors") is Array else []
		var clean := []
		for i in TEAM[slot].size():
			var c: String = colours[i] if i < colours.size() and colours[i] is String else ""
			clean.append(c if c.is_valid_html_color() else "")
		out[slot] = {"model": model, "colors": clean}
	var jersey: Dictionary = given["jersey"] if given.get("jersey") is Dictionary else {}
	var pattern := str(jersey.get("pattern", ""))
	out.jersey.pattern = pattern if PATTERNS.has(pattern) else PATTERNS.keys()[0]
	return out


static func colour(wear: Dictionary, slot: String, i: int) -> Color:
	var own: String = wear[slot].colors[i]
	return Color(own if own != "" else TEAM[slot][i])


## Files of the wardrobe: name in models/ -> [whose parts, part -> look, bends with the skeleton].
static func files() -> Dictionary:
	var out := {}
	for who: String in RIDERS:
		for g: String in KIT:
			if g != "tail" or RIDERS[who].tail: out["%s_%s" % [who, g]] = [who, KIT[g], false]
		for m: String in WEAR.jersey:
			out["%s_jersey_%s" % [who, m]] = [who, WEAR.jersey[m].parts, true]
			out[_arms(who, m)] = [who, WEAR.jersey[m].arms.merged(WATCH if m != "long" else {}), true]
		for m: String in WEAR.bibs: out["%s_bibs_%s" % [who, m]] = [who, WEAR.bibs[m].parts, true]
	for slot: String in ["helmet", "gloves", "shoes"]:
		for m: String in WEAR[slot]: out["%s_%s" % [slot, m]] = ["woman", WEAR[slot][m].parts, false]
	return out


## Bare arms are the same under every jersey that leaves them bare.
static func _arms(who: String, jersey: String) -> String:
	return "%s_arms_%s" % [who, "long" if jersey == "long" else "bare"]


## The file for a slot of an outfit. part "arms": what a jersey shows in first person as well.
static func file(who: String, wear: Dictionary, slot: String, part := "") -> String:
	var model: String = wear[slot].model
	if part == "arms": return _arms(who, model)
	return ("%s_%s" % [slot, model]) if slot in ["helmet", "gloves", "shoes"] else "%s_%s_%s" % [who, slot, model]


## One file of a rider as a node, ready to draw. slot: whose colours of the outfit it takes.
static func build(who: String, name: String, parent: Node3D, slot := "", wear := {}) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.name = name
	i.mesh = load("res://models/%s%s.res" % [Cyclist.folder, name])
	var bends := name.contains("_jersey_") or name.contains("_arms_") or name.contains("_bibs_")
	for s in i.mesh.get_surface_count():
		var kind: String = i.mesh.surface_get_name(s)
		var look: Array = LOOKS[kind]
		var m := Cyclist.cel(RIDERS[who].get(kind, look[0]), 0.35 if look[1] > 0.0 else 0.0, look[1])
		m.set_shader_parameter("gloss", look[2])
		if kind in ["skin", "blush", "crease"]: m.set_shader_parameter("shade", SKIN_SHADE)
		elif kind == "hair": m.set_shader_parameter("shade", HAIR_SHADE)
		if slot != "": dress(m, who, kind, slot, wear)
		# bending meshes keep their plain normals: the skeleton doesn't turn the extra ones
		if m.next_pass:
			m.next_pass.set_shader_parameter("welded", not bends)
			m.next_pass.set_shader_parameter("behind", 0.005)
		i.set_surface_override_material(s, m)
	parent.add_child(i)
	return i


## Gives one surface the outfit's colours.
static func dress(m: ShaderMaterial, who: String, kind: String, slot: String, wear: Dictionary) -> void:
	if kind == "sock_trim" or kind == "sock_second":      # the socks' hoops go with the jersey
		var hoop := 2 if kind == "sock_trim" else 1
		m.set_shader_parameter("col", colour(wear, "jersey", hoop))
		return
	var tint: Array = TINTS[slot].get(kind, [])
	if tint and wear[slot].colors[tint[0]] != "":
		m.set_shader_parameter("col", Color(wear[slot].colors[tint[0]]) * Color(tint[1], tint[1], tint[1]))
	if slot != "jersey": return
	var pattern: String = wear.jersey.pattern
	var printed: bool = kind == "cloth" or kind == "sleeve" or pattern != "stripe" and kind in ["white", "red", "blue"] and wear.jersey.model == "short"
	if printed:
		m.shader = print_shader()
		m.set_shader_parameter("pattern", PATTERNS.keys().find(pattern))
		m.set_shader_parameter("sleeves", RIDERS[who].sleeves)
		for i in 3: m.set_shader_parameter(["col", "second", "third"][i], colour(wear, "jersey", i))


static var _print: Shader

## The usual shading with a pattern on the cloth. Jerseys carry their place on the body in UV: metres to the right and up the back.
static func print_shader() -> Shader:
	if _print == null:
		_print = Shader.new()
		_print.code = Cyclist.CEL.code.replace("void vertex() {", """uniform vec4 second : source_color = vec4(1.0);
uniform vec4 third : source_color = vec4(1.0);
uniform int pattern = 0;
uniform float sleeves = 166.0;      // how far out they begin
float over(float d) { float w = fwidth(d); return smoothstep(-w, w, d); }
vec3 kit(vec2 p) {       // in millimetres
	float arm = over(abs(p.x) - sleeves);
	float hem = over(-198.0 - p.y) * (1.0 - arm);
	if (pattern == 0) return mix(mix(mix(col.rgb, third.rgb, over(p.y - 96.0)), second.rgb, over(p.y - 126.0)), second.rgb, max(arm, hem));
	if (pattern == 1) return mix(col.rgb, second.rgb, hem);
	if (pattern == 2) return mix(mix(col.rgb, second.rgb, over(abs(mod(p.y + 20.0, 84.0) - 42.0) - 21.0)), second.rgb, arm);
	if (pattern == 3) return mix(mix(col.rgb, second.rgb, over(p.x)), third.rgb, over(5.0 - abs(p.x)) * (1.0 - arm));
	if (pattern == 4) {
		float d = abs(p.x * 0.78 + p.y * 0.62 + 10.0) + arm * 100.0;
		return mix(mix(col.rgb, third.rgb, over(58.0 - d)), second.rgb, max(over(44.0 - d), hem));
	}
	vec2 cell = vec2(46.0, 46.0);
	vec2 q = vec2(p.x + (mod(floor(p.y / cell.y), 2.0) - 0.5) * cell.x * 0.5, p.y);
	return mix(col.rgb, second.rgb, max(over(13.0 - length(mod(q, cell) - cell * 0.5)) * (1.0 - arm), hem));
}
void vertex() {""").replace("	ALBEDO = c;", "	ALBEDO = kit(UV * 1000.0);")
	return _print

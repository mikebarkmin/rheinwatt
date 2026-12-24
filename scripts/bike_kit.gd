class_name BikeKit
## The bikes: what their CAD parts look like in the game, which of them move together, and how the rider fits.
## tools/import_bike.gd turns the parts into one mesh per group, with one surface per look.

## Part -> look, by group. A group is one mesh, models/BIKE_GROUP.res.
## places: where the CAD assembly holds the parts that have their own axes (mm, CAD axes).
## tail_lamp: the red light, right behind the seatpost.
## words: [word, look of the letters, look of the tube, line on which it lies (metres, game axes), height of the capitals, seen from the "sides" or the "top"];
## tools/bike_letters.gd presses them onto the tubes.
## bottles: on the down tube and on the seat tube, where the bottom stands and which way it points: (back, up).
## Positions are (forward, up) or (forward, up, right), in metres. Cables are listed for the right side;
## "both" are mirrored to the left.
const BIKES := {
	"road": {
		"name": "Road bike, red and white",
		"mass": 9.0,
		"rear": Vector2(-0.42, 0.34), "front": Vector2(0.60, 0.34), "wheel": 0.340,
		"grip": Vector3(0.598, 0.930, 0.200), "computer": Vector2(0.568, 0.937), "tail_lamp": Vector2(-0.192, 0.800),
		"label": "RHEINWATT",
		"words": [["RW", "white", "carbon", [Vector3(-0.02, 0.8929, -0.4367), Vector3(0.02, 0.8929, -0.4367)], 0.0085, "top"]],
		"bottles": [[Vector2(-0.0547, 0.4388), Vector2(-0.7169, 0.6972)], [Vector2(0.0006, 0.4984), Vector2(0.2915, 0.9566)]],
		"both": [[Vector3(0.60, 0.893, 0.186), Vector3(0.575, 0.872, 0.13), Vector3(0.535, 0.845, 0.06), Vector3(0.448, 0.770, 0.012)]],
		"single": [],
		"groups": {
			"body": {
				"frameset": "paint_red", "stays": "paint_white", "fork": "paint_white", "seatpost": "black", "rails": "metal", "saddle": "black",
				"chain": "chain", "derailleur": "black", "guide_wheels": "red", "front_derailleur": "black", "bar": "carbon", "tape": "tape",
				"tape_edge": "line", "trim": "red", "hoods": "hood", "levers": "lever", "paddles": "black", "mount": "black",
				"stem": "carbon", "stem_bolts": "metal", "stem_cap": "red", "spacers": "black", "computer": "black",
				"screen": "screen", "buttons": "red",
				"caliper_front": "black", "caliper_rear": "black",
			},
			"wheel": {"tyre": "rubber", "tyre_line": "tan", "rim": "carbon", "rim_line": "line_red", "spokes": "spokes", "rotor": "metal"},
			"cassette": {"cassette": "metal"},
			"cranks": {"chainrings": "metal", "crankset": "carbon"},
			"pedal": {"pedal": "black"},
		},
		"places": {
			"stem": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.99123, -0.13216), Vector3(0, 0.13216, 0.99123), Vector3(0, -400, 888)),
			"stem_bolts": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.99123, -0.13216), Vector3(0, 0.13216, 0.99123), Vector3(0, -400, 888)),
			"stem_cap": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.99123, -0.13216), Vector3(0, 0.13216, 0.99123), Vector3(0, -400, 888)),
			"computer": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.94275, -0.33349), Vector3(0, 0.33349, 0.94275), Vector3(0, -568, 937)),
			"screen": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.94275, -0.33349), Vector3(0, 0.33349, 0.94275), Vector3(0, -568, 937)),
			"buttons": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.94275, -0.33349), Vector3(0, 0.33349, 0.94275), Vector3(0, -568, 937)),
			"spacers": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.9724, -0.2335), Vector3(0, 0.2335, 0.9724), Vector3(0, -408.7, 836.5)),
			"caliper_front": Transform3D(Vector3(1, 0, 0), Vector3(-0, 0.61566, 0.78801), Vector3(0, -0.78801, 0.61566), Vector3(40.2, -559.37, 392.01)),
			"caliper_rear": Transform3D(Vector3(1, 0, 0), Vector3(0, -0.90631, 0.42262), Vector3(0, -0.42262, -0.90631), Vector3(40.2, 360.18, 367.89)),
		},
	},
	"cross": {
		"name": "Cross bike, grey and orange",
		"mass": 10.3,
		"rough": 0.5,             # its tyres lose half as much on gravel and stones
		"rear": Vector2(-0.437, 0.344), "front": Vector2(0.597, 0.344), "wheel": 0.344,
		"grip": Vector3(0.551, 0.944, 0.206), "computer": Vector2(0.539, 0.961), "tail_lamp": Vector2(-0.203, 0.800),
		"label": "",
		"words": [
			["RHEINWATT", "decal", "matt", [Vector3(0.040, 0.612, -0.478), Vector3(0.048, 0.478, -0.532), Vector3(0.054, 0.378, -0.580)], 0.027, "sides"],
			["RHEINWATT", "decal", "matt", [Vector3(0.03948, 0.56065, 0.27795), Vector3(0.04665, 0.49917, 0.32212), Vector3(0.05366, 0.43924, 0.36504)], 0.0125, "sides"],
			["RHEINWATT", "decal_orange", "matt", [Vector3(0.0, 0.822, 0.16912), Vector3(0.0, 0.882, 0.18784)], 0.0068, "sides"],
			["CROSS", "print", "paint_grey", [Vector3(0.0, 0.7843, 0.0), Vector3(0.0, 0.793, -0.110), Vector3(0.0, 0.8085, -0.250)], 0.013, "top"],
		],
		"bottles": [[Vector2(-0.0965, 0.5054), Vector2(-0.6527, 0.7577)], [Vector2(-0.0066, 0.4694), Vector2(0.2980, 0.9546)]],
		"both": [
			[Vector3(0.470, 0.912, 0.088), Vector3(0.548, 0.878, 0.074), Vector3(0.500, 0.800, 0.046), Vector3(0.366, 0.718, 0.0225)],
			[Vector3(0.470, 0.910, 0.095), Vector3(0.530, 0.862, 0.088), Vector3(0.470, 0.785, 0.053), Vector3(0.360, 0.711, 0.0235)],
		],
		"single": [
			[Vector3(0.470, 0.910, -0.080), Vector3(0.540, 0.850, -0.050), Vector3(0.512, 0.740, -0.034), Vector3(0.455, 0.680, -0.026)],      # front brake
			[Vector3(-0.420, 0.334, 0.066), Vector3(-0.478, 0.338, 0.074), Vector3(-0.502, 0.300, 0.075), Vector3(-0.474, 0.274, 0.066)],     # rear derailleur
		],
		"groups": {
			"body": {
				"frameset": "paint_grey", "stays": "paint_grey", "stay_paint": "matt", "fork": "matt",
				"fittings": "black", "seatpost": "matt", "rails": "black", "saddle": "matt",
				"saddle_base": "orange", "chain": "chain", "derailleur": "black", "derailleur_body": "gunmetal", "guide_wheels": "black",
				"front_derailleur": "gunmetal", "bar": "matt", "tape": "tape", "tape_orange": "orange_tape", "tape_edge": "line",
				"tape_edge_orange": "line_orange", "trim": "black", "hoods": "hood", "levers": "gunmetal", "lever_caps": "metal", "paddles": "black",
				"mount": "black", "stem": "matt", "stem_bolts": "metal", "stem_cap": "matt", "spacers": "matt", "computer": "black",
				"screen": "screen", "buttons": "orange", "caliper_front": "black", "caliper_rear": "black",
			},
			"wheel": {"tyre": "rubber", "tyre_line": "brown", "rim": "matt", "rim_line": "line_orange", "spokes": "spokes_black", "rotor": "metal"},
			"cassette": {"cassette": "metal"},
			"cranks": {"chainrings": "ring", "crankset": "gunmetal"},
			"pedal": {"pedal": "black"},
		},
		"places": {
			"stem": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.9534, -0.3018), Vector3(0, 0.3018, 0.9534), Vector3(0, -367.01, 908)),
			"stem_bolts": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.9534, -0.3018), Vector3(0, 0.3018, 0.9534), Vector3(0, -367.01, 908)),
			"stem_cap": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.9534, -0.3018), Vector3(0, 0.3018, 0.9534), Vector3(0, -367.01, 908)),
			"computer": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.94275, -0.33349), Vector3(0, 0.33349, 0.94275), Vector3(0, -539, 961)),
			"screen": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.94275, -0.33349), Vector3(0, 0.33349, 0.94275), Vector3(0, -539, 961)),
			"buttons": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.94275, -0.33349), Vector3(0, 0.33349, 0.94275), Vector3(0, -539, 961)),
			"spacers": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.9534, -0.3018), Vector3(0, 0.3018, 0.9534), Vector3(0, -380.62, 865)),
			"caliper_front": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.64279, 0.76604), Vector3(0, -0.76604, 0.64279), Vector3(40.2, -548.79, 401.45)),
			"caliper_rear": Transform3D(Vector3(1, 0, 0), Vector3(0, -0.9563, 0.29237), Vector3(0, -0.29237, -0.9563), Vector3(40.2, 365.28, 365.93)),
		},
	},
}

## Look -> [colour, outline in pixels, gloss].
const LOOKS := {
	"paint_red": [Color("ff3b4e"), 1.8, 0.7], "paint_white": [Color("ffffff"), 1.8, 0.5],
	"red": [Color("ff3b4e"), 1.1, 0.3], "white": [Color("ffffff"), 0.8, 0.0],
	"black": [Color("23273a"), 1.4, 0.35], "rubber": [Color("272b40"), 1.6, 0.0],
	"hood": [Color("3b425c"), 1.6, 0.0], "lever": [Color("a3acbb"), 1.4, 0.9],
	"carbon": [Color("343b52"), 1.6, 0.7], "tape": [Color("3d4560"), 1.6, 0.0], "line": [Color("1a1d2e"), 0.0, 0.0],
	"metal": [Color("c9d1da"), 1.1, 0.8], "chain": [Color("8b93a6"), 0.9, 0.5], "spokes": [Color("c9d1da"), 0.0, 0.0],
	"tan": [Color("e0a868"), 0.0, 0.0], "line_red": [Color("ff3b4e"), 0.0, 0.0],
	"screen": [Color("d8f7e4"), 0.0, 0.0],
	"paint_grey": [Color("b4bac9"), 1.8, 0.6], "matt": [Color("2b2f42"), 1.6, 0.25], "gunmetal": [Color("596274"), 1.4, 0.9],
	"ring": [Color("474e60"), 1.2, 0.5], "orange": [Color("ff6a2b"), 1.3, 0.2], "orange_tape": [Color("ff6a2b"), 1.6, 0.0],
	"line_orange": [Color("e0531a"), 0.0, 0.0], "decal": [Color("c6cbd8"), 0.0, 0.0], "decal_orange": [Color("ff6a2b"), 0.0, 0.0],
	"print": [Color("2b2f42"), 0.0, 0.0], "brown": [Color("b5795a"), 0.0, 0.0], "spokes_black": [Color("2b2f42"), 0.0, 0.0],
}


## One group of a bike as a node, ready to draw. wear: the outfit, for the tape on the bar.
static func build(bike: String, group: String, parent: Node3D, wear := {}) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = load("res://models/%s%s_%s.res" % [Cyclist.folder, bike, group])
	for s in i.mesh.get_surface_count():
		var look: Array = LOOKS[i.mesh.surface_get_name(s)]
		var m := Cyclist.cel(look[0], 0.35, look[1])
		m.set_shader_parameter("gloss", look[2])
		if i.mesh.surface_get_name(s) == "screen": m.set_shader_parameter("backlight", 0.85)
		if m.next_pass: m.next_pass.set_shader_parameter("welded", true)
		if wear: RiderKit.wrap(m, bike, i.mesh.surface_get_name(s), wear)
		i.set_surface_override_material(s, m)
	parent.add_child(i)
	return i


## The bottles in their cages. Their front, where the pattern is widest, looks to the sides.
static func bottles(bike: String, parent: Node3D, wear: Dictionary) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if wear.bottle.model == "none": return out
	for k: int in 2 if wear.bottle.two else 1:
		var i := MeshInstance3D.new()
		i.name = "bottle" + str(k)
		i.mesh = load("res://models/%sbottle_%s.res" % [Cyclist.folder, wear.bottle.model])
		var foot: Vector2 = BIKES[bike].bottles[k][0]
		var way: Vector2 = BIKES[bike].bottles[k][1]
		var up := Vector3(0, way.y, way.x)
		var tube := Vector3(0, -way.x, way.y) * (1.0 if k == 1 else -1.0)       # towards the frame
		i.transform = Transform3D(Basis(up.cross(tube), up, tube), Vector3(0, foot.y, foot.x))
		for s in i.mesh.get_surface_count():
			var part: String = i.mesh.surface_get_name(s)
			var m := Cyclist.cel(RiderKit.colour(wear, "bottle", {"bottle": 0, "lid": 2, "cap": 3, "cage": 4}[part]), 0.35, 1.4)
			m.set_shader_parameter("gloss", 0.9 if wear.bottle.model == "steel" and part == "bottle" else 0.5 if part == "bottle" else 0.2)
			if m.next_pass: m.next_pass.set_shader_parameter("welded", true)
			if part == "bottle": RiderKit.label(m, wear)
			i.set_surface_override_material(s, m)
		parent.add_child(i)
		out.append(i)
	return out

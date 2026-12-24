extends SceneTree
## Contact sheets of the wardrobe, to check new clothes:
##   godot --path . -s tools/outfit_shots.gd -- OUT_DIR SHEET[,SHEET]
## Sheets: helmet, jersey, bibs, gloves, shoes (every model on both riders), tape, bottle, pedal (all jerseys and bibs through a turn of the cranks), pattern, close, group, down (at the legs, from the eyes), knees (the hollow of the knee, from behind)
## and for the head: hair, glasses (every model on both riders), hats (every hair style under every helmet), colours (hair and eyes), sway (hanging hair), face (glasses from close by)
## BIKE=cross in the environment takes the other bike.
const TILE := Vector2i(400, 400)
static var HAT := OS.get_environment("HAT") if OS.has_environment("HAT") else "vented"
static var HAIR := OS.get_environment("HAIR") if OS.has_environment("HAIR") else ""
const EYES := {        # from, to, field of view
	"front": [Vector3(0.75, 1.55, -2.6), Vector3(0, 0.95, -0.15), 36.0], "side": [Vector3(3.0, 1.1, -0.2), Vector3(0, 0.92, -0.12), 36.0], "back": [Vector3(-1.1, 1.75, 2.5), Vector3(0, 0.98, -0.1), 34.0],
	"belly": [Vector3(1.4, 0.75, -1.5), Vector3(0, 1.1, -0.15), 34.0],
	"head": [Vector3(0.55, 1.75, -1.35), Vector3(0, 1.70, -0.33), 26.0], "head side": [Vector3(1.2, 1.72, -0.25), Vector3(0, 1.69, -0.29), 26.0], "head back": [Vector3(-0.6, 1.95, 0.75), Vector3(0, 1.69, -0.29), 26.0],
	"hair front": [Vector3(0, 1.62, -1.35), Vector3(0, 1.62, -0.33), 26.0], "hair behind": [Vector3(0, 1.85, 1.0), Vector3(0, 1.55, -0.2), 28.0], "hair far": [Vector3(1.5, 1.6, -0.9), Vector3(0, 1.5, -0.25), 30.0],
	"face": [Vector3(0, 1.64, -1.3), Vector3(0, 1.635, -0.4), 17.0], "face half": [Vector3(0.75, 1.68, -1.05), Vector3(0, 1.635, -0.4), 17.0],
	"face side": [Vector3(1.0, 1.64, -0.42), Vector3(0, 1.635, -0.37), 17.0], "face above": [Vector3(0.45, 2.0, -1.1), Vector3(0, 1.635, -0.4), 17.0],
	"hand": [Vector3(0.55, 1.25, -1.05), Vector3(0.2, 0.95, -0.55), 26.0], "hand top": [Vector3(0.12, 1.5, -0.35), Vector3(0.18, 0.93, -0.58), 34.0], "hand out": [Vector3(0.95, 1.05, -0.45), Vector3(0.2, 0.96, -0.5), 26.0],
	"foot": [Vector3(0.9, 0.42, -0.65), Vector3(0.1, 0.33, -0.1), 34.0], "foot in": [Vector3(1.0, 0.45, 0.45), Vector3(0.1, 0.33, -0.05), 34.0], "foot top": [Vector3(0.35, 0.95, -0.75), Vector3(0.1, 0.33, -0.12), 34.0],
	"legs": [Vector3(1.7, 0.75, -1.3), Vector3(0, 0.72, -0.05), 32.0], "legs back": [Vector3(1.2, 0.8, 1.6), Vector3(0, 0.75, 0.0), 32.0],
	"waist": [Vector3(1.25, 0.95, -0.7), Vector3(0, 1.1, -0.05), 30.0], "neck": [Vector3(0.5, 1.6, -1.5), Vector3(0, 1.35, -0.18), 30.0], "back close": [Vector3(-0.9, 1.7, 1.1), Vector3(0, 1.2, -0.05), 32.0], "cuffs": [Vector3(0.9, 1.45, -0.6), Vector3(0.18, 1.1, -0.38), 30.0],
	"bar": [Vector3(0.75, 1.25, -1.15), Vector3(0, 0.87, -0.55), 34.0], "bottles": [Vector3(1.35, 0.75, 0.05), Vector3(0, 0.60, 0.05), 32.0], "bottles front": [Vector3(0.95, 0.8, -0.95), Vector3(0, 0.60, 0.02), 32.0], "bottle close": [Vector3(0.80, 0.78, -0.80), Vector3(0, 0.57, -0.12), 17.0],
	"down": [Vector3(0, 1.50, -0.17), Vector3(0, 0.40, -0.42), 78.0], "down side": [Vector3(0, 1.50, -0.17), Vector3(0.32, 0.45, -0.25), 60.0],
	"knee back": [Vector3(0.45, 0.62, 0.75), Vector3(0.10, 0.72, -0.12), 26.0], "knee low": [Vector3(0.1, 0.35, 0.8), Vector3(0.10, 0.72, -0.12), 26.0],
	"eyes": [Vector3(0, 1.50, -0.17), Vector3(0, -0.77, -4.2), 78.0],
}
var views: Array[SubViewport] = []


func _init() -> void:
	_run.call_deferred()


func _shot(eye: String, who: String, wear: Dictionary, crank := 0.9, title := "") -> void:
	var v := SubViewport.new()
	v.size = TILE
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(v)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("9fc3dd")
	v.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -150, 0) if not eye.contains("back") else Vector3(-48, -20, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	v.add_child(sun)
	var bike := OS.get_environment("BIKE") if OS.has_environment("BIKE") else "road"
	var r := Cyclist.new(bike, who, wear)
	v.add_child(r)
	r.pose(crank, 0.0)
	r.set_first_person(eye == "eyes" or eye.begins_with("down"))
	var c := Camera3D.new()
	v.add_child(c)
	c.near = 0.03
	c.fov = EYES[eye][2]
	c.look_at_from_position(EYES[eye][0], EYES[eye][1])
	var l := Label.new()
	l.text = "%s %s" % [title, eye]
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("171329"))
	v.add_child(l)
	views.append(v)


func _sheet(file: String, wide: int) -> void:
	for k in 6: await process_frame
	var sheet := Image.create(TILE.x * wide, TILE.y * ceili(float(views.size()) / wide), false, Image.FORMAT_RGB8)
	for i in views.size():
		var im := views[i].get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % wide, i / wide) * TILE)
		views[i].queue_free()
	views.clear()
	sheet.save_jpg(file, 0.9)
	await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for sheet in args[1].split(","):
		match sheet:
			"helmet", "jersey", "bibs", "gloves", "shoes":
				var eyes: Array = {"helmet": ["head", "head side", "head back"], "jersey": ["front", "side", "back", "belly", "eyes"], "bibs": ["legs", "legs back", "front", "eyes"],
					"gloves": ["hand", "hand top", "hand out", "eyes"], "shoes": ["foot", "foot in", "foot top", "eyes"]}[sheet]
				for who: String in RiderKit.RIDERS:
					for m: String in RiderKit.WEAR[sheet]:
						for eye: String in eyes: _shot(eye, who, {sheet: {"model": m}}, 0.9, m)
					await _sheet("%s/%s_%s.jpg" % [args[0], sheet, who], eyes.size())
			"tape":
				for p: String in RiderKit.WRAPS:
					for eye: String in ["bar", "hand out", "eyes"]: _shot(eye, "woman", {"tape": {"pattern": p, "colors": ["", ""] if p == "own" else ["ffffff", "2f6bff"]}}, 0.9, p)
				await _sheet("%s/tape.jpg" % args[0], 6)
			"bottle":
				for m: String in RiderKit.WEAR.bottle:
					for eye: String in ["bottles", "bottles front"]: _shot(eye, "man", {"bottle": {"model": m, "two": true}}, 0.9, m)
				for p: String in RiderKit.PRINTS: _shot("bottle close", "man", {"bottle": {"model": "steel" if p == "skyline" else "wide" if p == "band" else "sport", "pattern": p, "colors": ["26305e", "ffd23e"]}}, 0.9, p)
				await _sheet("%s/bottle.jpg" % args[0], 6)
			"pedal":
				for who: String in RiderKit.RIDERS:
					for m in 4:
						for k in 6: _shot("legs" if k % 2 else "legs back", who, {"jersey": {"model": RiderKit.WEAR.jersey.keys()[m]}, "bibs": {"model": RiderKit.WEAR.bibs.keys()[m]}, "shoes": {"model": RiderKit.WEAR.shoes.keys()[m]}}, k * TAU / 6, "%d" % k)
					await _sheet("%s/pedal_%s.jpg" % [args[0], who], 6)
			"close":
				for who: String in RiderKit.RIDERS:
					for k in 4:
						for eye: String in ["foot", "foot in"]: _shot(eye, who, {"bibs": {"model": "tights"}, "shoes": {"model": RiderKit.WEAR.shoes.keys()[k]}}, 0.9 + k * PI / 2)
					for m: String in ["long", "loose", "vest"]:
						for eye: String in ["waist", "neck", "back close", "cuffs"]: _shot(eye, who, {"jersey": {"model": m}, "gloves": {"model": ["none", "long", "winter"][["long", "loose", "vest"].find(m)]}})
					await _sheet("%s/close_%s.jpg" % [args[0], who], 4)
			"hair":
				for who: String in RiderKit.RIDERS:
					for m: String in RiderKit.WEAR.hair:
						for eye: String in ["hair front", "head", "head side", "head back", "hair behind", "hair far"]: _shot(eye, who, {"hair": {"model": m}, "helmet": {"model": HAT}}, 0.9, m)
					await _sheet("%s/hair_%s.jpg" % [args[0], who], 6)
			"hats":
				for who: String in RiderKit.RIDERS:
					for eye: String in ["head", "head side", "head back"]:
						for m: String in RiderKit.WEAR.hair:
							for h: String in RiderKit.WEAR.helmet: _shot(eye, who, {"hair": {"model": m}, "helmet": {"model": h}}, 0.9, m)
						await _sheet("%s/hats_%s_%s.jpg" % [args[0], who, eye.replace(" ", "_")], 5)
			"face":
				for who: String in RiderKit.RIDERS:
					for m: String in RiderKit.WEAR.glasses.keys().slice(1):
						for eye: String in ["face", "face half", "face side", "face above"]: _shot(eye, who, {"glasses": {"model": m}, "hair": {"model": HAIR}}, 0.9, m)
					await _sheet("%s/face_%s.jpg" % [args[0], who], 4)
			"glasses":
				for who: String in RiderKit.RIDERS:
					for m: String in RiderKit.WEAR.hair:
						for g: String in RiderKit.WEAR.glasses.keys().slice(1): _shot("head", who, {"glasses": {"model": g}, "hair": {"model": m}}, 0.9, "%s %s" % [m, g])
					await _sheet("%s/glasses_%s.jpg" % [args[0], who], 4)
			"colours":
				for k in RiderKit.HAIR_PALETTE.size():
					var who: String = RiderKit.RIDERS.keys()[k % 2]
					_shot("face", who, {"hair": {"model": RiderKit.WEAR.hair.keys()[k % 8], "colors": [RiderKit.HAIR_PALETTE[k]]}, "eyes": {"colors": [RiderKit.EYE_PALETTE[k % RiderKit.EYE_PALETTE.size()]]}})
				await _sheet(args[0] + "/colours.jpg", 4)
			"sway":
				for who: String in RiderKit.RIDERS:
					for m: String in RiderKit.WEAR.hair:
						if not RiderKit.WEAR.hair[m].has("tail"): continue
						for k in 6: _shot("hair behind" if k % 2 else "hair far", who, {"hair": {"model": m}, "jersey": {"model": RiderKit.WEAR.jersey.keys()[k % 4]}}, k * TAU / 6, m)
				await _sheet(args[0] + "/sway.jpg", 6)
			"pattern":
				for m: String in ["short", "long", "loose"]:
					for p: String in RiderKit.PATTERNS: _shot("front" if m != "loose" else "back", "woman" if m != "long" else "man", {"jersey": {"model": m, "pattern": p, "colors": ["ffd23e", "1fae9b", "3a4058"]}}, 0.9, p)
				await _sheet(args[0] + "/pattern.jpg", 6)
			"knees":
				for who: String in RiderKit.RIDERS:
					for k in 8: _shot("knee back" if k < 4 else "knee low", who, {"bibs": {"model": "knee"}}, k * PI / 2 + 0.4, "%d" % k)
				await _sheet(args[0] + "/knees.jpg", 4)
			"down":
				for who: String in RiderKit.RIDERS:
					for w: Array in [["loose", "road"], ["tights", "high"], ["loose", "high"], ["knee", "cover"], ["shorts", "lace"]]:
						for k in 6: _shot("down" if k < 4 else "down side", who, {"bibs": {"model": w[0]}, "shoes": {"model": w[1]}}, k * PI / 2 + 0.4, "%s %s" % w)
					await _sheet("%s/down_%s.jpg" % [args[0], who], 6)
			"group":
				var g := preload("res://scripts/pace_group.gd").new()
				for i in g.bikes.size():
					for eye: String in ["front", "side", "back"]: _shot(eye, g.bikes[i].who, g.bikes[i].outfit, 0.9, g.NAMES[i])
				g.free()
				await _sheet(args[0] + "/group.jpg", 3)
	quit()

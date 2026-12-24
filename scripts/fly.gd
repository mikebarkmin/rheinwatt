class_name Fly
extends Node3D
## Fly mode for checking the map: free camera, coordinates, frame rate, and the streets one can ride in colour.
## The line "lat, lon, height, heading, pitch" on the panel can be typed into the "Go to" field to see exactly the same picture.

signal left

const TILE := 256.0
const REACH := 3                   # tiles of coloured streets in each direction
const WAY := Color(1.0, 0.16, 0.85, 0.5)
const JUNCTION := Color(1.0, 0.9, 0.0, 0.85)
const END := Color(1.0, 0.12, 0.1, 0.9)
const HELP := "WASD move · Q / E down, up · Shift fast · Ctrl slow · Wheel speed · Mouse look · Tab free the mouse\nG go to a place · C copy position · M mark · Ctrl+V paste image · N next fault · H colours on/off · F3 / Esc back"

var net: Streets
var city: Variant
var origin := Vector2.ZERO         # the world's zero point in city metres
var pos := Vector3.ZERO            # city metres, height above sea level
var yaw := 0.0
var pitch := -0.35
var speed := 40.0
var active := false
var coloured := true
var tiles := {}                    # Vector2i -> MeshInstance3D
var jobs := {}                     # Vector2i -> [task, holder]
var goto := LineEdit.new()
var _marks := 0                         # made since the start
var marking := false               # the field takes a remark about a fault instead of a place
var reference: Image
var attachment := Label.new()
var shown := -1                    # number of the fault last visited with N
var info := Label.new()
var target := {}                   # what the cross in the middle points at
var world_state := ""

var _over := CanvasLayer.new()
var _mat := ShaderMaterial.new()
var _wait := 0.0
var _worst := 0.0
var _said := ""
var _said_until := 0.0
var _time := 0.0
var _place := ["", ""]


func _ready() -> void:
	net = Streets.shared()
	city = Streets.terrain()
	_mat.shader = preload("res://shaders/overlay.gdshader")
	_over.layer = 5
	add_child(_over)
	var box := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.09, 0.08, 0.16, 0.78)
	back.set_content_margin_all(10)
	back.set_corner_radius_all(6)
	box.add_theme_stylebox_override("panel", back)
	box.position = Vector2(12, 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.add_child(box)
	var col := VBoxContainer.new()
	box.add_child(col)
	info.add_theme_font_size_override("font_size", 16)
	col.add_child(info)
	var key := RichTextLabel.new()
	key.bbcode_enabled = true
	key.fit_content = true
	key.autowrap_mode = TextServer.AUTOWRAP_OFF
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.text = "[color=#ff5ce0]■[/color] can be ridden   [color=#ffe600]■[/color] junction   [color=#ff3b30]■[/color] dead end"
	col.add_child(key)
	var help := Label.new()
	help.text = HELP
	help.add_theme_font_size_override("font_size", 14)
	help.modulate.a = 0.85
	col.add_child(help)
	goto.custom_minimum_size = Vector2(460, 40)
	goto.visible = false
	goto.text_submitted.connect(func(t: String) -> void:
		if marking:
			var before := _marks
			var result := mark(t)
			if _marks > before: _close_goto()
			_say(result)
		elif go_to(t):
			_close_goto()
		else:
			_say(Lang.t("“%s” is not on the map", t)))
	col.add_child(goto)
	attachment.hide()
	attachment.add_theme_font_size_override("font_size", 14)
	col.add_child(attachment)
	var cross := Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 26)
	cross.add_theme_constant_override("outline_size", 6)
	cross.add_theme_color_override("font_outline_color", Color("171329"))
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cross.grow_vertical = Control.GROW_DIRECTION_BOTH
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.add_child(cross)
	_over.visible = false


## Takes off at a point (city metres), looking along dir.
func start(from: Vector3, dir: Vector3) -> void:
	yaw = atan2(-dir.x, -dir.z)
	pitch = -0.35
	pos = from - Vector3(dir.x, 0, dir.z).normalized() * 30.0 + Vector3.UP * 18.0
	active = true
	_over.visible = true
	_worst = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## For a picture without texts.
func show_display(on: bool) -> void:
	_over.visible = on and active


func stop() -> void:
	active = false
	_over.visible = false
	_close_goto()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear()


func _exit_tree() -> void:
	_clear()


func _clear() -> void:
	for k in jobs:
		WorkerThreadPool.wait_for_task_completion(jobs[k][0])
	jobs.clear()
	for k in tiles:
		tiles[k].queue_free()
	tiles.clear()


## "lat, lon, height, heading, pitch". Heading 0 is north, 90 east; pitch below 0 looks down.
func code() -> String:
	var m := Landmarks.to_map(Vector2(pos.x, pos.z))
	return "%.6f, %.6f, %.1f, %.0f, %.0f" % [m.x, m.y, pos.y, fposmod(-rad_to_deg(yaw), 360.0), rad_to_deg(pitch)]


## Also takes streets, districts and map links. False when the place is not on the map.
func go_to(text: String) -> bool:
	var parts := text.split(",")
	if parts.size() == 5 and Array(parts).all(func(p: String) -> bool: return p.strip_edges().is_valid_float()):
		var p := Streets.project(parts[0].to_float(), parts[1].to_float())
		pos = Vector3(p.x, parts[2].to_float(), p.y)
		yaw = -deg_to_rad(parts[3].to_float())
		pitch = clampf(deg_to_rad(parts[4].to_float()), -1.55, 1.55)
		return true
	var n := net.find(text) if net else -1
	if n < 0:
		return false
	pos = net.node(n) + Vector3(sin(yaw), 0, cos(yaw)) * 40.0 + Vector3.UP * 25.0
	pitch = -0.5
	return true


## The list of faults, see tools/findings.py. The installed game cannot write into its package.
static var REVIEW := "res://review/" if FileAccess.file_exists("res://project.godot") else "user://review/"

## Notes a fault at this very view, with a picture. Returns what to tell the user.
func mark(text: String, dir := REVIEW) -> String:
	DirAccess.make_dir_recursive_absolute(dir + "marks")
	var id := "%s_%03d" % [Time.get_datetime_string_from_system().replace(":", "-"), Time.get_ticks_msec() % 1000]
	var at := pos if target.is_empty() else target.at as Vector3
	var m := Landmarks.to_map(Vector2(at.x, at.z))
	var s: int = target.get("seg", -1)
	var file := FileAccess.open(dir + "marks.jsonl", FileAccess.READ_WRITE if FileAccess.file_exists(dir + "marks.jsonl") else FileAccess.WRITE)
	if file == null:
		return "Could not write to the list"
	while FileAccess.file_exists(dir + "marks/" + id + ".jpg") or FileAccess.file_exists(dir + "marks/" + id + "-reference.png"):
		id += "_"
	var entry := {mark = id, lat = snappedf(m.x, 1e-6), lon = snappedf(m.y, 1e-6), view = code(), text = text if text != "" else "marked without a remark",
		street = net.name_of(s) if s >= 0 else "", kind = net.kinds[net.kind[net.sway[s]]] if s >= 0 else "", district = ", ".join(_place.filter(func(t: String) -> bool: return t != "")), picture = "marks/%s.jpg" % id}
	if reference:
		entry.reference = "marks/%s-reference.png" % id
		if reference.save_png(dir + entry.reference) != OK:
			file.close()
			return "Could not save the reference image"
	file.seek_end()
	file.store_line(JSON.stringify(entry))
	file.close()
	var image := get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	if image:
		image.save_jpg(dir + "marks/%s.jpg" % id, 0.9)
	_marks += 1
	return Lang.t("Marked with reference: " if reference else "Marked: ") + (text if text != "" else code())


## Flies to the next open fault in the list, the worst first.
func next_fault(dir := REVIEW) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "findings.json")) if FileAccess.file_exists(dir + "findings.json") else null
	if not data is Dictionary:
		return "There is no list of faults yet"
	var open: Array = data.items.values().filter(func(x: Dictionary) -> bool: return x.status == "open")
	if open.is_empty():
		return "No open faults"
	# what somebody has seen comes before what was only calculated
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x := [int(a.by == "scan"), -int(a.severity), int(a.id)]
		var y := [int(b.by == "scan"), -int(b.severity), int(b.id)]
		return x < y)
	var at := 0
	for i in open.size():
		if int(open[i].id) == shown:
			at = (i + 1) % open.size()
	shown = int(open[at].id)
	go_to(open[at].view)
	return Lang.t("#%d (%d open): %s", [shown, open.size(), open[at].text])


func _open_goto(for_mark := false) -> void:
	marking = for_mark
	goto.placeholder_text = "What is wrong here? Enter saves it with a picture" if for_mark else "Go to: street, district, map link or copied position"
	goto.visible = true
	goto.clear()
	goto.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


static func _clipboard_image() -> Image:
	if not DisplayServer.clipboard_has_image():
		return null
	# Some X11 clipboard owners send large PNGs in chunks that Godot cannot read.
	if DisplayServer.get_name() == "X11" and FileAccess.file_exists("/usr/bin/xclip"):
		var output := []
		var command := "timeout 3 /usr/bin/xclip -selection clipboard -out -target image/png | base64 -w0"
		if OS.execute("/bin/sh", ["-c", command], output) == OK and not output.is_empty() and not output[0].is_empty():
			var image := Image.new()
			if image.load_png_from_buffer(Marshalls.base64_to_raw(output[0])) == OK:
				return image
	return DisplayServer.clipboard_get_image()


func _attach(image: Image) -> void:
	if not goto.visible:
		_open_goto(true)
	reference = image
	attachment.text = Lang.t("Reference attached (%d × %d) · Paste to replace · Ctrl+Backspace to remove", [image.get_width(), image.get_height()])
	attachment.show()


func _close_goto() -> void:
	reference = null
	attachment.hide()
	marking = false
	goto.release_focus()
	goto.visible = false
	if active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _say(text: String, seconds := 3.0) -> void:
	_said = text
	_said_until = _time + seconds


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw - event.relative.x * 0.0025, -PI, PI)
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.55, 1.55)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 1.25, 1500.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 1.25, 1.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		var used := true
		if event.keycode == KEY_V and event.ctrl_pressed and (not goto.visible or marking):
			var image := _clipboard_image()
			if image and not image.is_empty():
				_attach(image)
			elif goto.visible:
				used = false  # leave text paste to the note field
			else:
				_say("Copy an image first")
		elif event.keycode == KEY_BACKSPACE and event.ctrl_pressed and reference:
			reference = null
			attachment.hide()
		elif goto.visible:
			if event.keycode == KEY_ESCAPE:
				_close_goto()
			else:
				used = false            # typing
		else:
			match event.keycode:
				KEY_ESCAPE, KEY_F3:
					left.emit()
				KEY_TAB:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
				KEY_G:
					_open_goto()
				KEY_C:
					DisplayServer.clipboard_set(code())
					_say("Position copied")
				KEY_M:
					_open_goto(true)
				KEY_N:
					_say(next_fault(), 12.0)
				KEY_H:
					coloured = not coloured
				_:
					used = false
		if used:
			get_viewport().set_input_as_handled()


func _wish() -> Vector3:
	if goto.visible:
		return Vector3.ZERO
	var held := func(a: Key, b: Key = KEY_NONE) -> float:
		return 1.0 if Input.is_physical_key_pressed(a) or b != KEY_NONE and Input.is_physical_key_pressed(b) else 0.0
	return Vector3(held.call(KEY_D, KEY_RIGHT) - held.call(KEY_A, KEY_LEFT), held.call(KEY_E) - held.call(KEY_Q), held.call(KEY_S, KEY_DOWN) - held.call(KEY_W, KEY_UP))


## Called by the game every frame before the world is updated.
func move(dt: float) -> void:
	_time += dt
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	var w := _wish()
	var fast := 6.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 0.15 if Input.is_physical_key_pressed(KEY_CTRL) else 1.0
	pos += (b * Vector3(w.x, 0, w.z) + Vector3.UP * w.y).limit_length(1.0) * speed * fast * dt
	pos.y = clampf(pos.y, -20.0, 3000.0)


## And afterwards, when the zero point is known.
func show_from(cam: Camera3D, zero: Vector2, dt: float) -> void:
	origin = zero
	cam.near = 0.2
	cam.fov = 65.0
	cam.transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), Vector3(pos.x - origin.x, pos.y, pos.z - origin.y))
	_update_tiles()
	_worst = maxf(_worst, dt)
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.25
		_aim()
		_write()
		_worst = 0.0


func _update_tiles() -> void:
	var mid := Vector2i((Vector2(pos.x, pos.z) / TILE).floor())
	for k: Vector2i in tiles.keys():
		if maxi(absi(k.x - mid.x), absi(k.y - mid.y)) > REACH + 1:
			tiles[k].queue_free()
			tiles.erase(k)
			continue
		tiles[k].visible = coloured
		tiles[k].position = Vector3(k.x * TILE - origin.x, 0, k.y * TILE - origin.y)
	if net == null or not coloured:
		return
	for k: Vector2i in jobs.keys():
		if WorkerThreadPool.is_task_completed(jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(jobs[k][0])
			var i := MeshInstance3D.new()
			i.mesh = jobs[k][1][0]
			i.material_override = _mat
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			i.position = Vector3(k.x * TILE - origin.x, 0, k.y * TILE - origin.y)
			add_child(i)
			tiles[k] = i
			jobs.erase(k)
	for ring in REACH + 1:
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var k := mid + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != ring or jobs.size() >= 2 or tiles.has(k) or jobs.has(k):
					continue
				var holder := [null]
				jobs[k] = [WorkerThreadPool.add_task(func() -> void: holder[0] = _mesh_of(k)), holder]


## Neighbours of a node along streets one can ride, each once: 1 is a dead end, 3 or more a junction.
func neighbours(n: int) -> Dictionary:
	var out := {}
	for s in net.inside(Rect2(net.flat(n), Vector2.ZERO).grow(0.5)):
		if net.sride[s] == 1:
			if net.sa[s] == n:
				out[net.sb[s]] = true
			elif net.sb[s] == n:
				out[net.sa[s]] = true
	return out


## Runs on a worker thread.
func _mesh_of(k: Vector2i) -> ArrayMesh:
	var base := Vector2(k) * TILE
	var box := Rect2(base, Vector2.ONE * TILE)
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var near := {}                      # node -> {neighbour: true}
	var wide := {}
	for s in net.inside(box):
		if net.sride[s] == 0:
			continue
		var half := clampf(net.width[net.sway[s]] / 20.0, 0.8, 5.0)
		for pair: Array in [[net.sa[s], net.sb[s]], [net.sb[s], net.sa[s]]]:
			if box.has_point(net.flat(pair[0])):
				near.get_or_add(pair[0], {})[pair[1]] = true
				wide[pair[0]] = maxf(wide.get(pair[0], 0.0), half)
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		if not box.has_point(Vector2(a.x + b.x, a.z + b.z) / 2.0):
			continue                        # another tile draws it
		var along := Vector2(b.x - a.x, b.z - a.z)
		var side := Vector3(-along.y, 0, along.x).normalized() * half * 0.7
		var parts := maxi(1, ceili(along.length() / 8.0))
		var last := _lifted(a, s)
		for i in range(1, parts + 1):
			var next := _lifted(a.lerp(b, i / float(parts)), s)
			var o := Vector3(base.x, 0, base.y)
			for q: Vector3 in [last - side, last + side, next + side, last - side, next + side, next - side]:
				v.append(q - o)
				c.append(WAY)
			last = next
	for n: int in near:
		var many: int = near[n].size()
		if many == 2:
			continue
		var p := net.node(n) - Vector3(base.x, 0, base.y)
		if city:
			p.y = maxf(p.y, _ground(net.flat(n), p.y))
		p.y += 0.45
		var r: float = maxf(wide[n], 1.6) if many > 2 else 2.2
		for i in 12:
			for q: Vector3 in [Vector3.ZERO, Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0)) * r, Vector3(cos(TAU * (i + 1) / 12.0), 0, sin(TAU * (i + 1) / 12.0)) * r]:
				v.append(p + q)
				c.append(JUNCTION if many > 2 else END)
	var mesh := ArrayMesh.new()
	if not v.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_COLOR] = c
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _lifted(p: Vector3, s: int) -> Vector3:
	if city and not net.has_flag(s, Streets.BRIDGE) and not net.has_flag(s, Streets.TUNNEL):
		p.y = maxf(p.y, _ground(Vector2(p.x, p.z), p.y))
	return p + Vector3.UP * 0.3


## The land at p, unless it is far above: then the street passes below it.
func _ground(p: Vector2, y: float) -> float:
	var h: float = city.height(p)
	return h if h < y + 2.5 else y


## What lies under the cross: the first street along the view, or the land.
func _aim() -> void:
	target = {}
	if city == null or net == null:
		return
	var dir := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD
	var hit := pos + dir * 600.0
	var land := false
	var step := 2.0
	var far := 0.0
	while far < 600.0:
		var p := pos + dir * far
		if p.y < city.height(Vector2(p.x, p.z)):
			hit = p
			land = true
			break
		far += step
		step = maxf(2.0, far * 0.02)
	var best := far
	var a := Vector2(pos.x, pos.z)
	var b := Vector2(hit.x, hit.z)
	for s in net.inside(Rect2(a, Vector2.ZERO).expand(b).grow(4.0)):
		var two := Geometry3D.get_closest_points_between_segments(pos, hit, net.node(net.sa[s]), net.node(net.sb[s]))
		var away := two[0].distance_to(pos)
		if two[0].distance_to(two[1]) < maxf(net.width[net.sway[s]] / 20.0, 1.2) and away < best + 12.0 and (not target.has("seg") or away < target.away):
			target = {seg = s, at = two[1], away = away}
	if target.is_empty() and land:
		target = {at = hit, away = far}


func _write() -> void:
	var here := Vector2(pos.x, pos.z)
	if net:
		_place = net.place(here)
	var rows := [Lang.t("%d FPS   slowest frame %.0f ms   %s", [Engine.get_frames_per_second(), _worst * 1000.0, world_state]), code(),
		Lang.t("%s   ·   %.0f m above ground   ·   speed %.0f m/s", [", ".join(_place.filter(func(t: String) -> bool: return t != "")) if _place[0] + _place[1] != "" else "outside the known districts",
			pos.y - (city.height(here) if city else 0.0), speed])]
	if target.is_empty():
		rows.append(Lang.t("Cross: nothing within 600 m"))
	else:
		var m := Landmarks.to_map(Vector2(target.at.x, target.at.z))
		rows.append(Lang.t("Cross: ") + "%.6f, %.6f" % [m.x, m.y] + Lang.t("   height %.1f m   %.0f m away", [target.at.y, target.away]))
		if target.has("seg"):
			var s: int = target.seg
			var way := net.sway[s]
			var traits := [net.kinds[net.kind[way]], Lang.t("%.1f m wide", net.width[way] / 10.0)]
			for f: Array in [[Streets.BRIDGE, "bridge"], [Streets.TUNNEL, "tunnel"], [Streets.ONEWAY, "one-way"]]:
				if net.has_flag(s, f[0]):
					traits.append(Lang.t(f[1]))
			traits.append(Lang.t("can be ridden" if net.sride[s] == 1 else "not rideable"))
			rows.append(Lang.t("“%s”   %s   (way %d, segment %d)", [net.name_of(s) if net.name_of(s) != "" else "no name", ", ".join(traits), way, s]))
	if _time < _said_until:
		rows.append(_said)
	info.text = "\n".join(rows)

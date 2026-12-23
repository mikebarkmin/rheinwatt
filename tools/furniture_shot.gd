extends SceneTree
## Contact sheet of the street furniture, a rider beside it for scale:
##   godot --path . -s tools/furniture_shot.gd -- OUT.png [turn=DEG] [KIND ...]
## Without kinds all are shown, each scaled to its tile. One or more kinds: side by side at true size.
var cam := Camera3D.new()
var stage := Node3D.new()
var turn := 28.0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ""
	var ids: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("turn="): turn = float(a.substr(5))
		elif out == "": out = a
		else: ids.append(a)
	if out == "":
		printerr("where to? give a file name")
		quit(1)
		return
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, 30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80
	root.add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("bfe3f2")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = e
	root.add_child(we)
	root.add_child(cam)
	root.add_child(stage)
	var ground := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(400, 400)
	ground.mesh = p
	ground.material_override = Cyclist.cel(Color("b9bcc6"), 0, 0)
	root.add_child(ground)
	cam.make_current()
	if ids.is_empty(): await _sheet(out)
	else:
		_row(ids)
		await _settle()
		root.get_texture().get_image().save_png(out)
	stage.free()
	quit()


func _settle() -> void:
	for i in 4: await process_frame


func _add(id: String, at: Vector3) -> AABB:
	var i := MeshInstance3D.new()
	i.mesh = Furniture.mesh(Furniture.KINDS.find(id))
	var mat := Cyclist.cel(Color.WHITE, 0, 1.4)          # as the game draws its roadside things
	mat.set_shader_parameter("vertex_colors", true)
	i.material_override = mat
	i.position = at
	i.rotation.y = deg_to_rad(turn)
	stage.add_child(i)
	return i.mesh.get_aabb()


func _row(ids: Array[String]) -> void:
	var x := 0.0
	var tall := 1.8
	for id in ids:
		var box := Furniture.mesh(Furniture.KINDS.find(id)).get_aabb()
		var r := maxf(box.size.x, box.size.z) / 2.0 + 0.35
		_add(id, Vector3(x + r, 0, 0))
		x += 2.0 * r
		tall = maxf(tall, box.end.y)
	var rider := Cyclist.new()
	stage.add_child(rider)
	rider.position = Vector3(x + 0.8, 0, 0)
	rider.rotation.y = 0.9
	x += 1.6
	cam.fov = 30
	var dist := maxf(tall * 0.62, x * 0.32) / tan(deg_to_rad(15.0))
	cam.position = Vector3(x / 2.0, 1.7, dist)
	cam.look_at(Vector3(x / 2.0, tall * 0.48, 0))


## Takes one picture per kind and puts them together.
func _sheet(out: String) -> void:
	const COLS := 8
	const TILE := Vector2i(300, 360)
	var rows := ceili(Furniture.KINDS.size() / float(COLS))
	var sheet := Image.create(COLS * TILE.x, rows * TILE.y, false, Image.FORMAT_RGB8)
	cam.fov = 30
	var name_tag := Label.new()
	name_tag.add_theme_font_size_override("font_size", 40)
	name_tag.add_theme_color_override("font_color", Color("171329"))
	root.add_child(name_tag)
	for k in Furniture.KINDS.size():
		for c in stage.get_children(): c.free()
		var box := _add(Furniture.KINDS[k], Vector3.ZERO)
		var tall := box.end.y
		var wide := maxf(box.size.x, box.size.z) * 1.05
		var view := maxf(tall * 1.32, wide * 1.42)
		var dist := view / 2.0 / tan(deg_to_rad(15.0))
		cam.position = Vector3(0, tall * 0.5 + dist * 0.12, dist)
		cam.look_at(Vector3(0, tall * 0.5, 0))
		await _settle()
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		var h := shot.get_height()
		var w := h * TILE.x / TILE.y
		name_tag.position = Vector2((shot.get_width() - w) / 2.0 + 14, 8)
		name_tag.text = "%s  %.1f m" % [Furniture.KINDS[k], tall]
		await _settle()
		shot = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot = shot.get_region(Rect2i((shot.get_width() - w) / 2, 0, w, h))
		shot.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, TILE), Vector2i(k % COLS, k / COLS) * TILE)
	sheet.save_png(out)

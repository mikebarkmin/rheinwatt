extends SceneTree
## The real city from the same viewpoint as in the game: tools/look.sh real OUT_DIR "lat, lon, height, heading, pitch" ...
## Ground: aerial photos (tools/aerial.py) on the surveyed land. Houses: the city's photo-textured model (tools/real_tiles.py),
## only in Heerdt, Lörick, Niederkassel, Oberkassel and the old town. Trees are missing in it. Reference only.

const REACH := 700.0
var cache := OS.get_environment("HOME") + "/.cache/cycloride-city/"
var made := {}
var world := Node3D.new()
var zero := Vector2.ZERO


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args().slice(1)
	DirAccess.make_dir_recursive_absolute(a[0])
	var city: City = Streets.terrain()
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cache + "real/index.json"))
	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.far = 1500.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a9cdea")
	cam.environment = env
	root.add_child(world)
	root.add_child(cam)
	var n := 0
	for x in a.slice(1):
		var w := Array(x.split(",")).map(func(t: String) -> float: return t.to_float())
		var p := Streets.project(w[0], w[1])
		if p.distance_to(zero) > 3000.0 or made.size() > 160:
			zero = p.snappedf(1000.0)
			for c in world.get_children():
				c.free()
			made.clear()
		for i in range(floori((p.x - REACH) / 250.0), floori((p.x + REACH) / 250.0) + 1):
			for j in range(floori((p.y - REACH) / 250.0), floori((p.y + REACH) / 250.0) + 1):
				if not made.has(Vector2i(i, j)):
					made[Vector2i(i, j)] = true
					_land(city, i, j)
		for name: String in index:
			var b: Array = index[name]
			if not made.has(name) and Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1]).grow(REACH * 0.7).has_point(p):
				made[name] = true
				_houses(cache + "real/" + name + ".bin")
		cam.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(w[4]), -deg_to_rad(w[3]), 0)), Vector3(p.x - zero.x, w[2], p.y - zero.y))
		for k in 4:
			await process_frame
		root.get_texture().get_image().save_jpg(a[0] + "/%02d.jpg" % n, 0.9)
		print("%02d.jpg  %s" % [n, x])
		n += 1
	quit()


var _photos := {}

func _paint(picture: Texture2D, c := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = picture
	m.albedo_color = c
	m.texture_repeat = false
	return m


func _land(city: City, i: int, j: int) -> void:
	var sq := Vector2i(floori(i / 4.0), floori(j / 4.0))
	if not _photos.has(sq):
		var f := cache + "aerial/%d_%d.jpg" % [sq.x, sq.y]
		_photos[sq] = _paint(ImageTexture.create_from_image(Image.load_from_file(f))) if FileAccess.file_exists(f) else _paint(null, Color("8a9a78"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in 32:
		for u in 32:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var q := Vector2(i, j) * 250.0 + Vector2(u + c.x, v + c.y) * 250.0 / 32.0
				st.set_uv(q / 1000.0 - Vector2(sq))
				st.add_vertex(Vector3(q.x - zero.x, city.height(q), q.y - zero.y))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _photos[sq]
	world.add_child(m)


func _houses(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	for k in f.get_32():
		var n := f.get_32()
		var size := f.get_32()
		var v := f.get_buffer(n * 12).to_vector3_array()
		var uv := f.get_buffer(n * 8).to_vector2_array()
		var pic := f.get_buffer(size)
		var image := Image.new()
		if size > 0:
			if pic[0] == 0xff: image.load_jpg_from_buffer(pic)
			elif pic[0] == 0x89: image.load_png_from_buffer(pic)
			else: image.load_webp_from_buffer(pic)
		if n == 0:
			continue
		for i in n:
			v[i] -= Vector3(zero.x, 0, zero.y)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = _paint(null, Color("9a8f88")) if image.is_empty() else _paint(ImageTexture.create_from_image(image))
		if not image.is_empty(): m.material_override.texture_repeat = true
		world.add_child(m)

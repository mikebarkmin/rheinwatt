class_name Posters extends Node3D
## Concert posters on the advertising columns and in the cases of the stop shelters near by: the covers of the game's own bands (music/covers).
## A child of Life; two draw calls. Further off the painted shapes of Furniture remain.

const SEEN := 95.0
const MOST := 40
const SIZE := 960                       # pixels of a sheet with four by four covers
const COLUMN := 12                      # numbers in Furniture.KINDS
const SHELTERS := {5: 4.0, 6: 6.4}      # and how long they are

var life: Life
var _wait := 0.0
var _base := Vector3.ZERO
var _columns: MultiMeshInstance3D
var _cases: MultiMeshInstance3D
var _files := PackedStringArray()       # the covers, see _prepare
var _sheets: Array[Image] = []
var _tasks: Array[int] = []
var _done := false


func _init(owner_life: Life) -> void:
	life = owner_life


## The covers take a third of a second to unpack and to make smaller. Other threads do that while one rides on: one step a frame here.
func _prepare() -> void:
	if _files.is_empty():
		for file in ResourceLoader.list_directory(Music.FOLDER + "/covers"):
			if file.ends_with(".webp"): _files.append(Music.FOLDER + "/covers/" + file)
		if _files.is_empty(): _done = true
		for file in _files: ResourceLoader.load_threaded_request(file)
		return
	if _sheets.size() < _files.size():
		var file := _files[_sheets.size()]
		if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		var image := (ResourceLoader.load_threaded_get(file) as Texture2D).get_image()
		_sheets.append(image)
		_tasks.append(WorkerThreadPool.add_task(_shrink.bind(image)))
		return
	if not _tasks.all(func(t: int) -> bool: return WorkerThreadPool.is_task_completed(t)): return
	_finish()
	var covers := Texture2DArray.new()
	covers.create_from_images(_sheets)
	_columns = _node(_column_mesh(), covers, _sheets.size(), 0.0)
	_cases = _node(_case_mesh(), covers, _sheets.size(), 1.0)
	_sheets.clear()
	_done = true


static func _shrink(image: Image) -> void:
	if image.is_compressed(): image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()


func _finish() -> void:
	for t in _tasks: WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()


func _exit_tree() -> void:
	_finish()


func _node(mesh: ArrayMesh, covers: Texture2DArray, sheets: int, shines: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/poster.gdshader")
	paint.set_shader_parameter("covers", covers)
	paint.set_shader_parameter("many", sheets * 16)
	paint.set_shader_parameter("shines", shines)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = paint
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-300, -60, -300), Vector3(600, 160, 600))
	add_child(n)
	return n


## Two rows of four, they hug the column. UV2.x: which one.
static func _column_mesh() -> ArrayMesh:
	var a := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array()]
	for row in 2:
		for k in 4:
			var from := (k + 0.5 * row) * TAU / 4.0 + 0.06
			var to := from + TAU / 4.0 - 0.12
			var y0 := 0.50 + row * 1.16 + 0.05 * (k % 2)
			for i in 5:
				var p := lerpf(from, to, i / 5.0)
				var q := lerpf(from, to, (i + 1) / 5.0)
				var low := Vector3(sin(p), 0, cos(p))
				var on := Vector3(sin(q), 0, cos(q))
				_quad(a, [low * 0.632 + Vector3.UP * y0, on * 0.632 + Vector3.UP * y0, on * 0.632 + Vector3.UP * (y0 + 0.98), low * 0.632 + Vector3.UP * (y0 + 0.98)], [low, on, on, low], i / 5.0, (i + 1) / 5.0, row * 4 + k)
	return _mesh(a)


## The case of a shelter has a picture on both sides. It stands at the left end; here is the middle of it.
static func _case_mesh() -> ArrayMesh:
	var a := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array()]
	for s: float in [1.0, -1.0]:
		var t := Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3(s * 0.112, 1.46, -0.08))
		var out := Vector3(s, 0, 0)
		_quad(a, [t * Vector3(-0.54, -0.54, 0), t * Vector3(0.54, -0.54, 0), t * Vector3(0.54, 0.54, 0), t * Vector3(-0.54, 0.54, 0)], [out, out, out, out], 0.0, 1.0, 0 if s > 0.0 else 1)
	return _mesh(a)


static func _quad(a: Array, p: Array, n: Array, u0: float, u1: float, slot: int) -> void:
	var uv := [Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(u0, 0)]
	for i: int in [0, 2, 1, 0, 3, 2]:
		a[0].append(p[i])
		a[1].append(n[i])
		a[2].append(uv[i])
		a[3].append(Vector2(slot, 0))


static func _mesh(a: Array) -> ArrayMesh:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = a[0]
	all[Mesh.ARRAY_NORMAL] = a[1]
	all[Mesh.ARRAY_TEX_UV] = a[2]
	all[Mesh.ARRAY_TEX_UV2] = a[3]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return m


func update(dt: float) -> void:
	if not _done: _prepare()
	if _columns == null: return
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.9
	var things := Things.shared()
	var c := Vector2(life._here.x, life._here.z)
	var found := [[], []]
	for i in things.inside(Rect2(c, Vector2.ZERO).grow(SEEN)):
		var k := things.kinds[i]
		if k != COLUMN and not SHELTERS.has(k): continue
		var at: Variant = things.spot_of(i)
		if at == null: continue
		var turn := Basis(Vector3.UP, things.spots[i * 3 + 2])
		found[0 if k == COLUMN else 1].append([Transform3D(turn, at if k == COLUMN else (at as Vector3) + turn * Vector3(-(float(SHELTERS[k]) / 2.0 - 0.12), 0, 0)), hash(i) % 1000])
	_base = life._here
	position = _base
	for k in 2:
		var mm := ([_columns, _cases][k] as MultiMeshInstance3D).multimesh
		var many := mini(found[k].size(), MOST)
		for j in many:
			var t: Transform3D = found[k][j][0]
			mm.set_instance_transform(j, Transform3D(t.basis, t.origin - _base))
			mm.set_instance_custom_data(j, Color(found[k][j][1], 0, 0, 0))
		mm.visible_instance_count = many

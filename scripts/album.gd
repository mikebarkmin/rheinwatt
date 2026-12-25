class_name Album extends Node
## Takes a picture of the ride by itself, where it is most beautiful: at a landmark, by the river, or at least once on the way. The
## best one is kept until the end and shown there. Pictures lie in user://pictures; F12 adds more, see save().

const FOLDER := "user://pictures"
const SIZE := Vector2i(1280, 720)
const APART := 45.0                    # seconds between two pictures

var best: Image
var best_score := 0.0
var caption := ""
var _view := SubViewport.new()
var _cam := Camera3D.new()
var _wait := APART
var _coming := -1                      # frames until the picture can be read
var _next := []                        # [score, caption]
var _tasks := []


func _ready() -> void:
	_view.size = SIZE
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(_cam)
	_cam.far = 8000.0
	add_child(_view)


func reset() -> void:
	best = null
	best_score = 0.0
	caption = ""
	_wait = 60.0
	_coming = -1


## Every frame of the ride. `score`: how much there is to see here; `at`: where it is, seen from the rider, or ZERO.
func step(dt: float, score: float, text: String, rider: Transform3D, at: Vector3, alone: bool) -> void:
	_wait -= dt
	if _coming >= 0:
		_coming -= 1
		if _coming < 0: _read()
		return
	if _wait > 0.0 or score <= best_score or DisplayServer.get_name() == "headless": return
	_wait = APART
	_next = [score, text]
	_place(rider, at, alone)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_coming = 3                            # by then the graphics card is done and nobody has to wait


## Beside the road and a little away from it there may be a wall, so the camera stays over the road: the sight behind the rider, as well as that goes.
func _place(rider: Transform3D, at: Vector3, alone: bool) -> void:
	var b := Transform3D(Basis.looking_at(-rider.basis.z), rider.origin)
	var ahead := at == Vector3.ZERO or at.normalized().dot(-rider.basis.z.normalized()) > -0.2
	var side := signf(at.dot(b.basis.x)) if at != Vector3.ZERO else 1.0
	if alone:                              # the rider's own eyes: no rider in the picture
		_cam.look_at_from_position(b * Vector3(0, 1.9, -0.8), b * Vector3(side * 1.5, 2.3, -8.0) if ahead else b * Vector3(side * 6.0, 2.6, -3.0))
		_cam.fov = 62.0
	elif ahead:
		_cam.look_at_from_position(b * Vector3(-side * 1.5, 1.25, 3.6), b * Vector3(side * 0.9, 1.75, -3.0))
		_cam.fov = 58.0
	else:
		_cam.look_at_from_position(b * Vector3(-side * 1.3, 1.2, -4.2), b * Vector3(side * 0.7, 1.55, 1.5))
		_cam.fov = 52.0
	_cam.near = 0.1


func _read() -> void:
	var i := _view.get_texture().get_image()
	if i == null or i.is_empty(): return
	best = i
	best_score = _next[0]
	caption = _next[1]


## Writes a picture beside the game, so that nothing stops for it.
func save(picture: Image, name: String) -> void:
	_tasks = _tasks.filter(func(t: int) -> bool:
		if not WorkerThreadPool.is_task_completed(t): return true
		WorkerThreadPool.wait_for_task_completion(t)
		return false)
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		DirAccess.make_dir_recursive_absolute(FOLDER)
		picture.save_jpg("%s/%s.jpg" % [FOLDER, name], 0.9)))


## The picture of a saved ride, or null.
static func of(file: String) -> Texture2D:
	var path := "%s/%s.jpg" % [FOLDER, file.get_basename()]
	if file == "" or not FileAccess.file_exists(path): return null
	var i := Image.load_from_file(path)
	return ImageTexture.create_from_image(i) if i else null


func _exit_tree() -> void:
	for t: int in _tasks: WorkerThreadPool.wait_for_task_completion(t)

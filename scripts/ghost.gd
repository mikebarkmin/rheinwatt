class_name Ghost extends Node3D
## The rider's own best ride on a GPX route, riding along as a pale figure. Kept in user://bests, one file for each rider and route.

const FOLDER := "user://bests"
var bike: Cyclist
var pale := ShaderMaterial.new()
var line := Glide.new()
var track := PackedFloat32Array()      # distance at every full second
var seconds := 0.0                     # what it took


static func file_of(route: Route, who: String) -> String:
	var a := route.lat_lon(0.0)
	return "%s/%s.dat" % [FOLDER, ("%s|%s|%d|%.4f %.4f" % [who, route.name, roundi(route.length / 20.0), a.x, a.y]).md5_text()]


func _init() -> void:
	hide()
	pale.shader = preload("res://shaders/ghost.gdshader")


## Loads the best ride, if there is one.
func load_best(route: Route, who: String, figure: Cyclist) -> void:
	track = PackedFloat32Array()
	seconds = 0.0
	line = Glide.new()
	hide()
	if route is Roam:
		return
	var f := FileAccess.open(file_of(route, who), FileAccess.READ)
	if f == null:
		return
	var data: Variant = f.get_var()
	if not data is Dictionary or not data.get("track") is PackedFloat32Array or data.track.size() < 2:
		return
	track = data.track
	seconds = data.seconds
	if bike:
		bike.free()
	Cyclist.folder = "light/"
	bike = Cyclist.new(figure.bike, figure.who, figure.outfit)
	Cyclist.folder = ""
	bike.show_on_computer("", "")
	for n: Node in bike.find_children("*", "GeometryInstance3D", true, false):
		if n.has_meta("glow"):
			n.hide()
		elif n is MeshInstance3D and n.mesh:
			for k in n.mesh.get_surface_count():
				n.set_surface_override_material(k, pale)
			n.material_override = null
		elif n is not MeshInstance3D:
			n.hide()
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bike)
	show()


func is_there() -> bool:
	return track.size() > 1


func at(time: float) -> float:
	var f := clampf(time, 0.0, track.size() - 1.001)
	return lerpf(track[int(f)], track[int(f) + 1], f - int(f))


## When it was at distance d.
func time_at(d: float) -> float:
	var i := clampi(track.bsearch(d), 1, track.size() - 1)
	return i - 1 + clampf((d - track[i - 1]) / maxf(track[i] - track[i - 1], 0.01), 0.0, 1.0)


func place(route: Route, time: float, mine: float) -> void:
	if not is_there():
		return
	var d := at(time)
	bike.visible = time < seconds and absf(d - mine) > 1.6 and d < route.length - 1.0      # nobody rides inside it
	if not bike.visible:
		return
	var way := line.step(route, d)
	var basis := Basis.looking_at(way.dir)
	bike.transform = Transform3D(basis, way.pos - basis.x * 0.35 + Vector3.UP * 0.015)
	bike.pose(d * TAU / 6.0, d * TAU / bike.kit.wheel)


## Keeps a finished ride if it was the fastest. Returns the best time before, or 0.
func keep(route: Route, who: String, ridden: PackedFloat32Array, took: float) -> float:
	var before := seconds
	if route is Roam or ridden.size() < 10 or before > 0.0 and took >= before:
		return before
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var f := FileAccess.open(file_of(route, who), FileAccess.WRITE)
	if f:
		f.store_var({track = ridden, seconds = took})
	return before

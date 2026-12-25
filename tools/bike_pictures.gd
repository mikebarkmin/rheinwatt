extends SceneTree
## The little pictures for choosing a bike, models/bike_ID.webp. Needs a display; run it again when a bike has changed:
##   XDG_DATA_HOME=$(mktemp -d) gamescope --backend headless -W 1280 -H 720 -- godot --path . --audio-driver Dummy -s tools/bike_pictures.gd [-- OUT_DIR]
const SIZE := Vector2i(360, 224)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = (OS.get_cmdline_user_args() as Array + ["res://models"])[0]
	for id: String in BikeKit.BIKES:
		var v := SubViewport.new()
		v.size = SIZE * 3                      # drawn larger, for smooth edges
		v.own_world_3d = true
		v.transparent_bg = true
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42, 60, 0)
		v.add_child(sun)
		var r := Cyclist.new(id)
		v.add_child(r)
		r.pose(0.5, 0.0)
		r.show_on_computer("", "")
		for n: Node3D in r.shoes + [r.head, r.skeleton]: n.hide()
		for n in r.get_children(): if n is MeshInstance3D and n.position in r.grips.values(): n.hide()      # the gloves
		var c := Camera3D.new()
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.keep_aspect = Camera3D.KEEP_WIDTH
		c.size = 1.86
		v.add_child(c)
		var middle := Vector3(0, 0.49, -(BikeKit.BIKES[id].front.x + BikeKit.BIKES[id].rear.x) / 2.0)
		c.look_at_from_position(middle + Vector3(3.0, 0.5, -0.9), middle)
		for k in 6: await process_frame
		var im := v.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		im.save_webp("%s/bike_%s.webp" % [out, id], true, 0.9)
		v.queue_free()
		await process_frame
	quit()

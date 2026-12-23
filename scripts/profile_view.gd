class_name ProfileView extends Control
## Elevation profile coloured by gradient, or the route seen from above.

var route: Route
var progress := -1.0         # metres; negative hides the marker
var from_above := false
var _shape := PackedVector2Array()
var _colors := PackedColorArray()


func show_route(r: Route) -> void:
	route = r
	_layout()


func set_progress(d: float) -> void:
	progress = d
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	_shape.clear()
	_colors.clear()
	if route == null or size.x < 10:
		return
	var n := 240
	for i in n + 1:
		var d := route.length * i / n
		_colors.append(Route.grade_color(route.mean_grade(d, d + maxf(route.length / n, 20.0))))
		if from_above:
			_shape.append(route.pts[mini(int(d / Route.STEP), route.pts.size() - 1)])
		else:
			# at least 60 m of range, so a flat route looks flat
			var span := maxf(route.max_ele - route.min_ele, 60.0)
			_shape.append(Vector2(size.x * i / n, size.y - 4 - (route.ele_at(d) - route.min_ele) / span * (size.y - 18)))
	if from_above:
		var box := Rect2(_shape[0], Vector2.ZERO)
		for p in _shape:
			box = box.expand(p)
		var s := minf((size.x - 16) / maxf(box.size.x, 1), (size.y - 16) / maxf(box.size.y, 1))
		for i in _shape.size():
			_shape[i] = size / 2 + (_shape[i] - box.get_center()) * s
	queue_redraw()


func _draw() -> void:
	if _shape.size() < 2:
		return
	if not from_above:
		for i in _shape.size() - 1:
			var a := _shape[i]
			var b := _shape[i + 1]
			draw_colored_polygon(PackedVector2Array([a, b, Vector2(b.x, size.y), Vector2(a.x, size.y)]), Color(_colors[i], 0.9))
		draw_polyline(_shape, Color.WHITE, 2.0, true)
	else:
		draw_polyline(_shape, Color("171329"), 7.0, true)
		draw_polyline_colors(_shape, _colors, 4.0, true)
	if progress >= 0.0:
		var f := clampf(progress / route.length, 0, 1) * (_shape.size() - 1)
		var i := mini(int(f), _shape.size() - 2)
		var p := _shape[i].lerp(_shape[i + 1], f - i)
		if not from_above:
			draw_rect(Rect2(0, 0, p.x, size.y), Color(0.07, 0.07, 0.2, 0.35))
			draw_line(Vector2(p.x, 0), Vector2(p.x, size.y), Color.WHITE, 2.0)
		draw_circle(p, 7.0, Color("171329"))
		draw_circle(p, 5.0, Color("ff3b4e"))

class_name StreetMap extends Control
## Free roam: the streets around the rider, seen from above with the direction of travel up.

const REACH := 330.0               # metres to the edge

var roam: Roam
var at := 0.0
var _middle := Vector2.INF         # streets are collected again after some distance
var explorer: Explorer             # ridden streets shine
var _segs := {}                    # key of a piece -> its two ends around _middle
var _done := PackedVector2Array()
var _seen := -1
var _lines := {}                   # width -> pairs of points around _middle


func show_roam(r: Roam) -> void:
	roam = r
	_middle = Vector2.INF


func set_progress(d: float) -> void:
	at = d
	if roam and is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if roam == null:
		return
	var i := clampi(int(at / Route.STEP), 0, roam.pts.size() - 2)
	var p := roam.pts[i].lerp(roam.pts[i + 1], clampf(at / Route.STEP - i, 0.0, 1.0))
	if p.distance_to(_middle) > 120.0:
		_middle = p
		_lines.clear()
		_segs.clear()
		_seen = -1
		var net := roam.net
		for s in net.inside(Rect2(p, Vector2.ZERO).grow(REACH * 1.5 + 120.0)):
			if net.sride[s] == 1:
				var wide := 1.5 if net.rank(net.sway[s]) < 45 else 2.5 if net.rank(net.sway[s]) < 65 else 4.0
				var list: PackedVector2Array = _lines.get_or_add(wide, PackedVector2Array())
				list.append_array([net.flat(net.sa[s]) - _middle, net.flat(net.sb[s]) - _middle])
				_lines[wide] = list
				if explorer and Explorer.counts(net, s): _segs[Explorer.key(net, s)] = [list[-2], list[-1]]
	if explorer and _seen != explorer.changed:
		_seen = explorer.changed
		_done.clear()
		for k: Vector2i in _segs:
			if explorer.ridden.has(k): _done.append_array(_segs[k])
	var ahead := roam.pts[mini(i + 5, roam.pts.size() - 1)] - roam.pts[maxi(i - 2, 0)]
	var turn := -ahead.angle() - PI / 2.0
	var zoom := size.x / 2.0 / REACH
	var centre := Vector2(size.x / 2.0, size.y * 0.66)
	draw_set_transform(centre + ((_middle - p) * zoom).rotated(turn), turn, Vector2.ONE * zoom)
	for wide in _lines:
		draw_multiline(_lines[wide], Color("7d86c4"), wide / zoom)
	if not _done.is_empty(): draw_multiline(_done, Color("ffc83d"), 2.0 / zoom)
	draw_set_transform(centre, turn, Vector2.ONE * zoom)
	var path := PackedVector2Array()
	for k in range(maxi(i - 40, 0), mini(i + 130, roam.pts.size()), 1):
		path.append(roam.pts[k] - p)
	if path.size() > 1:
		draw_polyline(path, Color("35d07f"), 4.0 / zoom)
	draw_set_transform(centre)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7, 7), Vector2(0, 3), Vector2(-7, 7)]), Color("ff3b4e"))
	draw_set_transform(Vector2.ZERO)
	var j := roam.next_junction(at)
	if not j.is_empty():
		var q: Vector2 = (roam.pts[mini(int(j.arc / Route.STEP), roam.pts.size() - 1)] - p).rotated(turn) * zoom + centre
		if Rect2(Vector2.ZERO, size).has_point(q):
			draw_circle(q, 5.0, Color.WHITE)

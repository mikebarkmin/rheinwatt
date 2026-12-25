extends Control
## All routes with a picture of where they go: the rider's own tracks, the tours and the ones that came with the game.
## Own tracks can be brought along and deleted here.
signal chosen(path: String)
signal deleted(path: String)
signal closed

const OWN := "user://routes/"                  # where tracks go that the rider opens
const LEFT := 410.0
const SOFT := Color("b9c4ff")
const INK := Color("10132f")
const LINE := Color("ff3b4e")
const Map := preload("res://scripts/explorer_page.gd")

var entries: Array = []                        # [path, name]
var pick := ""
var km := 20                                   # wanted length of a tour
var middle := Vector2.ZERO
var zoom := 0.05                               # pixels a metre
var view := Control.new()
var list := VBoxContainer.new()
var title := UI._label("", 26)
var info := UI._label("", 16, SOFT)
var notice := UI._label("", 15, Color("ffc83d"))
var open_button := Button.new()
var ride := Button.new()
var delete := Button.new()
var sure := ConfirmationDialog.new()
var buttons := {}                              # path -> its button
var line := PackedVector2Array()               # the route shown, in city metres
var in_city := true
var _known := {}                               # path -> [line, inside the map]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var back := ColorRect.new()
	back.color = INK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_left = LEFT
	view.clip_contents = true
	view.draw.connect(_paint)
	view.gui_input.connect(_move)
	view.resized.connect(_fit)
	add_child(view)
	var style := UI._box(UI.NAVY)
	style.set_content_margin_all(24)
	var panel := UI._panel(style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size.x = LEFT
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(UI._label("ROUTES", 34))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)
	col.add_child(scroll)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.hide()
	col.add_child(notice)
	open_button.text = "Open GPX"
	open_button.tooltip_text = "Bring a track along from your bike computer or from the web. The game keeps a copy; you can also drop the file on this window."
	delete.text = "Delete"
	delete.pressed.connect(_ask)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for b: Button in [open_button, delete]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	col.add_child(row)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	ride.text = "Take this route"
	ride.pressed.connect(func() -> void: _take(pick))
	var done := Button.new()
	done.text = "Close  (Esc)"
	done.pressed.connect(close)
	for b: Button in [done, ride]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 46
		last.add_child(b)
	col.add_child(last)
	var head := VBoxContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 20
	head.offset_top = 14
	head.offset_right = -20
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Label in [title, info]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", INK)
		head.add_child(l)
	view.add_child(head)
	sure.title = "Delete a route"
	sure.ok_button_text = "Delete"
	sure.cancel_button_text = "Keep"
	sure.add_theme_stylebox_override("panel", UI._box(Color("171c44")))
	sure.confirmed.connect(_delete)
	add_child(sure)


## Tracks of the rider: only these can be deleted.
static func is_own(path: String) -> bool:
	return path != "roam" and not path.begins_with(Tours.PATH) and (not path.begins_with("res://") or path.begins_with("res://my_rides/"))


## all: [path, name] of every route on offer, in the order of the menu.
func open(all: Array, now: String, length: int) -> void:
	entries = all
	km = length
	_fill()
	notice.hide()
	show()
	pick = ""
	show_route(now if buttons.has(now) else entries[0][0])
	buttons[pick].grab_focus()


func _fill() -> void:
	for n in list.get_children():
		list.remove_child(n)
		n.queue_free()
	buttons.clear()
	var groups := [["MY TRACKS", entries.filter(func(e: Array) -> bool: return is_own(e[0]))],
		["THROUGH THE CITY", entries.filter(func(e: Array) -> bool: return e[0] == "roam" or e[0].begins_with(Tours.PATH))],
		["MORE ROUTES", entries.filter(func(e: Array) -> bool: return e[0].begins_with("res://") and not is_own(e[0]))]]
	for g: Array in groups:
		if g[1].is_empty() and g[0] != "MY TRACKS": continue
		list.add_child(UI._label(g[0], 14, Color("8fd0ff")))
		if g[1].is_empty(): list.add_child(UI._note("None yet. Open a GPX track to ride where you like."))
		for e: Array in g[1]:
			var b := Button.new()
			b.text = Lang.t(e[1]).get_slice(": ", 1) if e[0].begins_with(Tours.PATH) else Lang.route(e[1])
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			b.tooltip_text = b.text
			b.tooltip_auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			b.toggle_mode = true
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 16)
			b.custom_minimum_size.y = 34
			b.pressed.connect(show_route.bind(e[0]))
			b.gui_input.connect(func(i: InputEvent) -> void: if i is InputEventMouseButton and i.double_click: _take(e[0]))
			list.add_child(b)
			buttons[e[0]] = b


## Shows where a route goes, without loading the land.
func show_route(path: String) -> void:
	pick = path
	for p: String in buttons: buttons[p].set_pressed_no_signal(p == path)
	title.text = buttons[path].text
	delete.disabled = not is_own(path)
	delete.tooltip_text = "Only your own tracks can be deleted" if delete.disabled else "Takes this track out of the game"
	line = PackedVector2Array()
	in_city = true
	if path == "roam":
		info.text = "Ride where you like: at every junction you choose the way."
	elif path.begins_with(Tours.PATH):
		var id := path.trim_prefix(Tours.PATH)
		var long := Tours.closest(id, km)
		line = tour_line(id, long)
		info.text = Lang.t("%.1f km", Tours.all()[id].km[str(long)].m / 1000.0) + "   ·   " + Lang.t(Tours.all()[id].text)
	else:
		if not _known.has(path): _known[path] = track_line(path)
		line = _known[path][0]
		in_city = _known[path][1]
		var far := 0.0
		for i in range(1, line.size()): far += line[i].distance_to(line[i - 1])
		if line.size() < 2: info.text = "This file has no track with at least two points."
		else: info.text = Lang.t("%.1f km", far / 1000.0) + ("" if in_city else "   ·   " + Lang.t("outside the city map, the land there is made up"))
	ride.disabled = path != "roam" and line.size() < 2
	_fit()


static func tour_line(id: String, long: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps: Array = Tours.all()[id].km[str(long)].line
	var p := Vector2.ZERO
	for i in range(0, steps.size(), 2):
		p += Vector2(steps[i], steps[i + 1]) / 10.0
		out.append(p)
	return out


## The points of a GPX file in metres, and whether any of it lies on the city map.
static func track_line(path: String) -> Array:
	var out := PackedVector2Array()
	var inside := false
	var from: Array = []
	for t: Array in Route._without_strays(Route.read_gpx(path)):
		if from.is_empty(): from = t
		inside = inside or Streets.covers(t[0], t[1])
		out.append(Streets.project(t[0], t[1]))
	if not inside and not from.is_empty():        # far away a metre of longitude is another one: measured from its own start
		var wide := cos(deg_to_rad(from[0])) / cos(deg_to_rad(Streets.LAT))
		for i in out.size(): out[i].x *= wide
	return [out, inside]


## The whole route in the picture, or the whole map.
func _fit() -> void:
	if view.size.x < 10.0: return
	var box := Rect2(Map.CORNER, Vector2(3712, 2688) * 8.0)
	if line.size() > 1:
		box = Rect2(line[0], Vector2.ZERO)
		for p in line: box = box.expand(p)
	middle = box.get_center()
	zoom = clampf(minf((view.size.x - 90.0) / maxf(box.size.x, 1.0), (view.size.y - 190.0) / maxf(box.size.y, 1.0)), 0.0005, 0.6)
	middle.y -= 40.0 / zoom                    # the name stands above it
	view.queue_redraw()


func _at(p: Vector2) -> Vector2:
	return (p - middle) * zoom + view.size / 2.0


func _paint() -> void:
	var ground: Texture2D = Map.overview()
	if in_city and ground: view.draw_texture_rect(ground, Rect2(_at(Map.CORNER), Vector2(ground.get_size()) * 8.0 * zoom), false, Color(0.62, 0.65, 0.82))
	if line.size() < 2: return
	var seen := PackedVector2Array()
	for p in line:
		var q := _at(p)
		if seen.is_empty() or seen[-1].distance_squared_to(q) > 2.0: seen.append(q)
	if seen.size() < 2: seen.append(seen[0] + Vector2.RIGHT)
	view.draw_polyline(seen, INK, 9.0, true)
	view.draw_polyline(seen, LINE, 5.0, true)
	var gap := 0.0                             # little arrows show which way round it goes
	for i in range(1, seen.size()):
		gap += seen[i].distance_to(seen[i - 1])
		if gap < 95.0: continue
		gap = 0.0
		var way := (seen[i] - seen[maxi(i - 3, 0)]).normalized()
		var side := way.orthogonal()
		view.draw_colored_polygon(PackedVector2Array([seen[i] + way * 8.0, seen[i] - way * 6.0 + side * 6.5, seen[i] - way * 6.0 - side * 6.5]), Color.WHITE)
	for end: Array in [[seen[-1], Color.WHITE], [seen[0], Color("3ddc84")]]:
		view.draw_circle(end[0], 10.0, INK)
		view.draw_circle(end[0], 7.5, end[1])


func _move(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: middle -= e.relative / zoom
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var under: Vector2 = (e.position - view.size / 2.0) / zoom
		var next := clampf(zoom * (1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), 0.0005, 1.2)
		middle += under - under * zoom / next
		zoom = next
	else: return
	view.queue_redraw()


func say(text: String) -> void:
	notice.text = text
	notice.show()


func _take(path: String) -> void:
	if ride.disabled: return
	close()
	chosen.emit(path)


func _ask() -> void:
	sure.dialog_text = Lang.t("Delete “%s”?\n\nThe file goes into the bin of your computer. Your rides on it stay in the logbook.", title.text)
	sure.popup_centered()
	sure.get_cancel_button().grab_focus()


func _delete() -> void:
	var path := pick
	if (path.begins_with("user://") or path.begins_with("res://my_rides/")) and not Riders.throw_away(path):      # any other file belongs to somebody else: it only leaves the list
		say("It could not be moved to the bin.")
		return
	var next := ""
	var own: Array = entries.filter(func(e: Array) -> bool: return is_own(e[0]))
	for i in own.size(): if own[i][0] == path and own.size() > 1: next = own[i + 1][0] if i + 1 < own.size() else own[i - 1][0]
	entries = entries.filter(func(e: Array) -> bool: return e[0] != path)
	_known.erase(path)
	_fill()
	show_route(next if next != "" else entries[0][0])
	buttons[pick].grab_focus()
	deleted.emit(path)


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

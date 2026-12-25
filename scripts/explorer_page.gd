extends Control
## The whole map with every street the rider has ridden, the landmarks they have been to, and how much of each district is done.
signal go(place: String)
signal closed

const CORNER := Vector2(-13312, -14336)       # of city/map/overview.png, 8 m a pixel
const GOLD := Color("ffc83d")
const SOFT := Color("b9c4ff")

var explorer: Explorer
var ground: Texture2D
var middle := Vector2.ZERO                    # city metres in the middle of the picture
var zoom := 0.05                              # pixels a metre
var view := Control.new()
var head := UI._label("", 36)
var sums := UI._label("", 16, SOFT)
var list := VBoxContainer.new()
var mystery := Button.new()                    # turns the list of districts into the list of secrets
var hint := UI._label("", 16)
var done := Button.new()
var _lines := PackedVector2Array()
var _over := ""
var _drawn := -1
var _pressed := Vector2.INF


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var back := ColorRect.new()
	back.color = Color("10132f")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_left = 390
	view.clip_contents = true
	view.draw.connect(_paint)
	view.gui_input.connect(_move)
	add_child(view)
	var style := UI._box(UI.NAVY)
	style.set_content_margin_all(26)
	var panel := UI._panel(style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size.x = 390
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	head.text = "EXPLORER"
	col.add_child(head)
	sums.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sums)
	mystery.toggle_mode = true
	mystery.toggled.connect(func(_on: bool) -> void: _fill())
	col.add_child(mystery)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	col.add_child(scroll)
	done.text = "Close  (Esc)"
	done.pressed.connect(close)
	col.add_child(done)
	hint.add_theme_constant_override("outline_size", 8)
	hint.add_theme_color_override("font_outline_color", Color("10132f"))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position += Vector2(16, -34)
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(hint)


static var _overview: ImageTexture

static func overview() -> ImageTexture:
	if _overview == null and FileAccess.file_exists("res://city/map/overview.png"):
		var i := Image.new()
		i.load_png_from_buffer(FileAccess.get_file_as_bytes("res://city/map/overview.png"))
		i.generate_mipmaps()
		_overview = ImageTexture.create_from_image(i)
	return _overview


func open(from: Explorer, here: Vector2) -> void:
	explorer = from
	ground = overview()
	var km := 0.0
	for n: String in explorer.metres: km += explorer.metres[n] / 1000.0
	var all := 0.0
	for n: String in Explorer.totals(): all += Explorer.totals()[n] / 1000.0
	sums.text = Lang.t("%.1f of %d km of named streets\n%d of %d landmarks", [km, roundi(all), explorer.stamps.size(), Explorer.STAMPS.size()])
	mystery.set_pressed_no_signal(false)
	_fill()
	if _drawn != explorer.changed or explorer.who != get_meta("who", ""):
		_collect()
		_drawn = explorer.changed
		set_meta("who", explorer.who)
	middle = here
	zoom = 0.09
	_say("")
	show()
	view.queue_redraw()
	done.grab_focus()


func _fill() -> void:
	for n in list.get_children(): n.free()
	var n_found := 0
	for id: String in Secrets.LIST: n_found += int(explorer.secrets.has(id))
	mystery.text = Lang.t("Back to the districts") if mystery.button_pressed else Lang.t("Secrets   %d of %d", [n_found, Secrets.LIST.size()])
	if mystery.button_pressed:
		for id: String in Secrets.LIST: _secret(id)
		return
	var names: Array = Explorer.totals().keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		var x := explorer.percent(a)
		var y := explorer.percent(b)
		return x > y if x != y else a.naturalnocasecmp_to(b) < 0)
	for n: String in names: _district(n)


## A secret: its name once it is found, before that only a hint.
func _secret(id: String) -> void:
	var there := explorer.secrets.has(id)
	var name := UI._label(Secrets.LIST[id].name if there else "? ? ?", 17, GOLD if there else SOFT)
	var text := UI._label(Secrets.LIST[id].hint, 15, Color.WHITE if there else Color(SOFT, 0.85))
	if id == "gnomes":
		var left := []
		for i in Secrets.GNOMES.size():
			if not explorer.secrets.has(Secrets.gnome(i)): left.append(Secrets.GNOMES[i][0])
		text.text = Lang.t("%d of %d garden gnomes on bicycles found by the road.%s", [Secrets.GNOMES.size() - left.size(), Secrets.GNOMES.size(), "" if left.is_empty() else Lang.t(" Still missing: %s", ", ".join(left))])
	for l: Label in [name, text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	list.add_child(gap)


func _district(name: String) -> void:
	var b := Button.new()
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 15)
	var part := explorer.percent(name)
	b.text = name
	b.custom_minimum_size.y = 32
	b.tooltip_text = Lang.t("%.1f of %.1f km", [explorer.metres.get(name, 0.0) / 1000.0, Explorer.totals()[name] / 1000.0])
	b.add_theme_color_override("font_color", Color.WHITE if part > 0.0 else SOFT)
	var tail := UI._label("%.0f %%" % part if part >= 1.0 or part == 0.0 else "< 1 %", 15, GOLD if part > 0.0 else Color(SOFT, 0.6))
	tail.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	tail.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tail.position.x -= 10
	b.add_child(tail)
	var bar := ColorRect.new()
	bar.color = GOLD
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.anchor_right = part / 100.0
	bar.offset_top = -3
	b.add_child(bar)
	b.pressed.connect(func() -> void:
		var net := Streets.shared()
		for d: Array in net.districts:
			if d[1] == name.get_slice(", ", 0) and (not ", " in name or Explorer.district(net, (d[2] as Rect2).get_center()).ends_with(name.get_slice(", ", 1)) or d[0] == 10):
				middle = (d[2] as Rect2).get_center()
				zoom = clampf(minf(view.size.x / d[2].size.x, view.size.y / d[2].size.y) * 0.9, 0.02, 0.6)
				view.queue_redraw()
				return)
	list.add_child(b)


func _collect() -> void:
	_lines.clear()
	var net := Streets.shared()
	for k: Vector2i in explorer.ridden:
		for s in net.inside(Rect2(Vector2(k) * 2.0, Vector2.ZERO).grow(1.5)):
			if Explorer.key(net, s) == k and Explorer.counts(net, s): _lines.append_array([net.flat(net.sa[s]), net.flat(net.sb[s])])


func _at(p: Vector2) -> Vector2:
	return (p - middle) * zoom + view.size / 2.0


func _paint() -> void:
	var from := _at(CORNER)
	view.draw_texture_rect(ground, Rect2(from, Vector2(ground.get_size()) * 8.0 * zoom), false, Color(0.52, 0.55, 0.72))
	if not _lines.is_empty():
		view.draw_set_transform(view.size / 2.0 - middle * zoom, 0.0, Vector2.ONE * zoom)
		view.draw_multiline(_lines, Color("10132f"), 6.5 / zoom)
		view.draw_multiline(_lines, GOLD, 3.5 / zoom)
		view.draw_set_transform(Vector2.ZERO)
	var font := get_theme_default_font()
	for id: String in Explorer.STAMPS:
		var p := _at(Explorer.spot(id))
		if not Rect2(Vector2.ZERO, view.size).grow(20.0).has_point(p): continue
		var been: bool = explorer.stamps.has(id)
		view.draw_circle(p, 8.0, Color("10132f"))
		view.draw_circle(p, 6.0, GOLD if been else Color("6b75b8"))
		if been: view.draw_circle(p, 2.5, Color("10132f"))
		if id == _over or zoom > 0.22:
			view.draw_string_outline(font, p + Vector2(13, 6), Lang.t(Explorer.STAMPS[id]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 7, Color("10132f"))
			view.draw_string(font, p + Vector2(13, 6), Lang.t(Explorer.STAMPS[id]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15)


func _say(id: String) -> void:
	_over = id
	hint.text = "Drag to move, scroll to come closer, click a landmark to start there" if id == "" else Lang.t("%s   ·   %s   ·   click to start there", [Explorer.STAMPS[id], "been there" if explorer.stamps.has(id) else "not yet"]) + ("\n" + Guide.about(id) if Guide.FACTS.has(id) else "")


func _near(p: Vector2) -> String:
	for id: String in Explorer.STAMPS:
		if _at(Explorer.spot(id)).distance_to(p) < 13.0: return id
	return ""


func _move(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT: middle -= e.relative / zoom
		_say(_near(e.position))
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var under: Vector2 = (e.position - view.size / 2.0) / zoom
			var next := clampf(zoom * (1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), 0.02, 1.2)
			middle += under - under * zoom / next
			zoom = next
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: _pressed = e.position
			elif _pressed.distance_to(e.position) < 5.0 and _near(e.position) != "":
				var ll := _lat_lon(Explorer.spot(_near(e.position)))
				close()
				go.emit("%.6f, %.6f" % [ll.x, ll.y])
				return
	middle = middle.clamp(CORNER, CORNER + Vector2(ground.get_size()) * 8.0)
	view.queue_redraw()


## The way back from Streets.project.
static func _lat_lon(p: Vector2) -> Vector2:
	var one := Streets.project(Streets.LAT + 0.01, Streets.LON + 0.01)
	return Vector2(Streets.LAT + 0.01 * p.y / one.y, Streets.LON + 0.01 * p.x / one.x)


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

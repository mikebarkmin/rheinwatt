extends Control
## Chooses what the rider wears, their hair and eyes, and the tape, bottles and neon lights on the bike. It takes the place of the menu on the left; the rider beside it changes at once.
## Drag with the mouse to walk round them, scroll to come closer.
signal changed(outfit: Dictionary)
signal closed

const BLUE := Color("8fd0ff")
## What the camera looks at (metres, in front of the rider is negative) and from how far, and from which side.
const LOOK := {
	"hair": [Vector3(0, 1.62, -0.28), 1.10, 0.75], "eyes": [Vector3(0, 1.63, -0.38), 0.62, 0.30], "glasses": [Vector3(0, 1.63, -0.36), 0.72, 0.50],
	"helmet": [Vector3(0, 1.66, -0.30), 1.35, 0.65], "jersey": [Vector3(0, 1.20, -0.12), 2.1, 0.75], "bibs": [Vector3(0, 0.80, -0.05), 2.3, 1.05],
	"gloves": [Vector3(0, 0.98, -0.52), 1.25, 0.55], "shoes": [Vector3(0, 0.36, -0.08), 1.7, 1.0],
	"tape": [Vector3(0, 0.88, -0.56), 1.15, 0.95], "bottle": [Vector3(0, 0.58, -0.08), 1.25, 0.80], "neon": [Vector3(0, 0.55, 0.05), 2.3, 2.2],
}
var outfit := RiderKit.outfit()
var who := "woman"
var slot := "helmet"
var turn := 0.65                # where the camera stands round the rider, 0 = in front
var near := 1.0
var tabs := {}                  # slot -> button
var models := {}                # model -> button, of the slot shown
var patterns := {}
var many: Array = []            # the buttons for one and two bottles
var swatches: Array = []        # one dictionary html -> button for each colour
var choices := VBoxContainer.new()
var done := Button.new()
var _focus: Vector3 = LOOK.helmet[0]
var _far: float = LOOK.helmet[1]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.11, 0.27, 0.92)
	style.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size.x = 470
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	_label(col, "OUTFIT", 36)
	var row := GridContainer.new()
	row.columns = 4
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	col.add_child(row)
	for id: String in RiderKit.SLOTS:
		var b := _choice(row, RiderKit.SLOTS[id], show_slot.bind(id), 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs[id] = b
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	col.add_child(scroll)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 6)
	scroll.add_child(choices)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	col.add_child(last)
	_plain(last, "Team kit", func() -> void: wear(_own())).tooltip_text = "Back to the clothes the game starts with, without glasses. Hair and eyes stay as they are"
	_plain(last, "Surprise me", func() -> void: wear(surprise().merged(_own(), true) if slot not in RiderKit.OWN else outfit.merged(new_face(), true))).tooltip_text = "Something else to wear; in Hair and Eyes, other hair and eyes"
	done.text = "Done"
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(close)
	last.add_child(done)
	var hint := Label.new()
	hint.text = "Drag to turn, scroll to come closer"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_constant_override("outline_size", 8)
	hint.add_theme_color_override("font_outline_color", Color("171329"))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.position += Vector2(-20, -34)      # above the line that names the map data
	add_child(hint)


func _label(parent: Control, text: String, size: int, color := Color.WHITE) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


func _plain(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## A button that stays lit while it is the choice.
func _choice(parent: Control, text: String, action: Callable, size := 16) -> Button:
	var b := _plain(parent, text, action)
	b.toggle_mode = true
	b.add_theme_font_size_override("font_size", size)
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color("ff3b4e")
	lit.skew = Vector2(0.12, 0)
	lit.set_content_margin_all(8)
	for state: String in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(state, lit)
	var calm := lit.duplicate() as StyleBoxFlat
	calm.bg_color = Color("2a3170")
	b.add_theme_stylebox_override("normal", calm)
	var over := lit.duplicate() as StyleBoxFlat
	over.bg_color = Color("3b459a")
	b.add_theme_stylebox_override("hover", over)
	return b


func open(from: Dictionary, figure := "woman") -> void:
	who = figure
	outfit = RiderKit.outfit(from)
	get_parent().menu.hide()
	show()
	show_slot(slot)
	_focus = LOOK[slot][0]
	_far = LOOK[slot][1]
	tabs[slot].grab_focus()


func close() -> void:
	hide()
	get_parent().menu.show()
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		turn = wrapf(turn - event.relative.x * 0.008, -PI, PI)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: near = maxf(near * 0.92, 0.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: near = minf(near / 0.92, 1.8)


## Where the camera stands and what it looks at, both from the rider. The panel on the left stays clear.
func camera(dt: float) -> Array[Vector3]:
	var soft := 1.0 - exp(-dt * 7.0)
	_focus = _focus.lerp(LOOK[slot][0], soft)
	_far = lerpf(_far, LOOK[slot][1] * near, soft)
	var from := Vector3(sin(turn), 0.16, -cos(turn)) * _far
	var aside := Vector3(cos(turn), 0, sin(turn)) * _far * 0.24
	return [_focus + from + aside, _focus + aside]


func show_slot(id: String) -> void:
	if id != slot: turn = LOOK[id][2]
	slot = id
	for t: String in tabs: tabs[t].set_pressed_no_signal(t == slot)
	for c in choices.get_children():
		choices.remove_child(c)
		c.queue_free()
	models.clear()
	patterns.clear()
	many.clear()
	swatches.clear()
	var all_models: Array = RiderKit.WEAR[slot].keys()
	if slot == "hair":      # the rider's own first
		all_models.erase(RiderKit.RIDERS[who].hair_style)
		all_models.push_front(RiderKit.RIDERS[who].hair_style)
	if all_models.size() > 1: _label(choices, "STYLE" if slot == "hair" else "MODEL", 14, BLUE)
	var grid := _grid(2)
	for m: String in all_models if all_models.size() > 1 else []:
		models[m] = _choice(grid, RiderKit.WEAR[slot][m].name, _pick_model.bind(m), 15)
	if slot == "bottle":
		_label(choices, "HOW MANY", 14, BLUE)
		var both := _grid(2)
		many = [_choice(both, "One", _pick_many.bind(false), 15), _choice(both, "Two", _pick_many.bind(true), 15)]
	if RiderKit.PRINTED.has(slot):
		_label(choices, "PATTERN", 14, BLUE)
		var three := _grid(3)
		for p: String in RiderKit.PRINTED[slot]: patterns[p] = _choice(three, RiderKit.PRINTED[slot][p], _pick_pattern.bind(p), 14)
	for i in RiderKit.COLOURS[slot].size():
		_label(choices, Lang.t(RiderKit.COLOURS[slot][i]).to_upper(), 14, BLUE)
		var row := _grid(8)
		var all := {}
		for html: String in _palette(i):
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 26)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(_pick_colour.bind(i, html))
			b.add_child(_mark())
			row.add_child(b)
			all[html] = b
		swatches.append(all)
	_show_choice()


## The mark on the chosen colour: a white frame with a dark one inside it, so it shows on white as well as on black.
func _mark() -> Panel:
	var outer := Panel.new()
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inner := outer.duplicate() as Panel
	for each: Array in [[outer, Color.WHITE], [inner, Color("171329")]]:
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.border_color = each[1]
		s.set_border_width_all(3)
		each[0].add_theme_stylebox_override("panel", s)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	outer.add_child(inner)
	return outer


func _grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.child_entered_tree.connect(func(c: Node) -> void: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL)
	choices.add_child(g)
	return g


## Lights up what is chosen. Colours that the model doesn't have are hidden.
func _show_choice() -> void:
	var mine: Dictionary = outfit[slot]
	for m: String in models: models[m].set_pressed_no_signal(m == (RiderKit.hair_style(who, outfit) if slot == "hair" else mine.model))
	for p: String in patterns:
		patterns[p].set_pressed_no_signal(p == mine.get("pattern", ""))
		patterns[p].disabled = mine.model in ["vest", "none"]
	for i in many.size():
		many[i].set_pressed_no_signal(mine.two == (i == 1))
		many[i].disabled = mine.model == "none"
	for i in swatches.size():
		var now := RiderKit.colour(outfit, slot, i, who).to_html(false)
		for html: String in swatches[i]:
			var b: Button = swatches[i][html]
			b.disabled = mine.model == "none"
			for state: String in ["normal", "hover", "pressed", "disabled"]:
				var s := StyleBoxFlat.new()
				s.bg_color = Color(html).lightened(0.15) if state == "hover" else Color(html)
				if state == "disabled": s.bg_color.a = 0.15
				b.add_theme_stylebox_override(state, s)
			var frame: Panel = b.get_child(0)
			frame.visible = html == now and not b.disabled


func _pick_model(id: String) -> void:
	outfit[slot].model = "" if slot == "hair" and id == RiderKit.RIDERS[who].hair_style else id      # the rider's own is no choice, like the team's colours
	_say()


func _pick_pattern(id: String) -> void:
	outfit[slot].pattern = id
	_say()


func _pick_many(two: bool) -> void:
	outfit.bottle.two = two
	_say()


func _pick_colour(i: int, html: String) -> void:
	outfit[slot].colors[i] = "" if html == RiderKit.standard(slot, i, who) else html      # the team's colour is no choice of its own
	_say()


func wear(what: Dictionary) -> void:
	outfit = RiderKit.outfit(what)
	_say()


func _say() -> void:
	_show_choice()
	changed.emit(outfit.duplicate(true))


func _palette(i: int) -> Array:
	return RiderKit.PALETTES[slot][i] if RiderKit.PALETTES.has(slot) else RiderKit.PALETTE


## What belongs to the rider and not to the kit.
func _own() -> Dictionary:
	return {"hair": outfit.hair, "eyes": outfit.eyes}


static func new_face() -> Dictionary:
	return {"hair": {"model": RiderKit.WEAR.hair.keys().pick_random(), "colors": [RiderKit.HAIR_PALETTE.pick_random()]}, "eyes": {"colors": [RiderKit.EYE_PALETTE.pick_random()]}}


## Something new to wear, in two or three colours that run through the whole outfit.
static func surprise() -> Dictionary:
	var colours := RiderKit.PALETTE.duplicate()
	colours.shuffle()
	var dark: String = ["26305e", "3a4058"].pick_random()
	var light: String = ["ffffff", "b9c1d6"].pick_random()
	colours = colours.filter(func(c: String) -> bool: return c not in ["26305e", "3a4058", "ffffff", "b9c1d6"])
	var a: String = colours[0]
	var b: String = [colours[1], light, dark].pick_random()
	var out := {
		"helmet": {"colors": [[a, light, dark].pick_random(), b, a]}, "jersey": {"colors": [a, b, light], "pattern": RiderKit.PATTERNS.keys().pick_random()},
		"bibs": {"colors": [dark, a, light]}, "gloves": {"colors": [[a, dark].pick_random(), light]}, "shoes": {"colors": [[light, dark, a].pick_random(), b]},
		"glasses": {"colors": [["23273a", a, light].pick_random(), RiderKit.LENS_PALETTE.pick_random()]},
		"tape": {"colors": [[dark, light, a].pick_random(), b], "pattern": RiderKit.WRAPS.keys().slice(1).pick_random()},
		"bottle": {"colors": [a, light, dark, b, dark], "pattern": RiderKit.PRINTS.keys().pick_random(), "two": randf() < 0.4},
		"neon": {"colors": [RiderKit.NEON_PALETTE.pick_random(), RiderKit.NEON_PALETTE.pick_random()]},
	}
	for id: String in out: out[id].model = RiderKit.WEAR[id].keys().pick_random()
	return out

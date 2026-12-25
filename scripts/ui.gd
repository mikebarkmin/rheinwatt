class_name UI extends CanvasLayer
## Menu, ride display, pause and result screens. Only shows things and emits signals.

signal route_picked(path: String)
signal real_toggled(on: bool)
signal bike_picked(id: String)
signal figure_picked(id: String)
signal start_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal pause_pressed
signal view_pressed
signal fly_pressed
signal power_changed(watts: float)
signal place_entered(text: String)
signal steered(step: int)
signal turned_back
signal zones_changed
signal ftp_accepted
signal race_wanted
signal length_picked(km: int)
signal effort_picked(id: String)
signal look_wanted
signal end_pressed
signal save_wanted
signal turn_wanted(way: int)

const NAVY := Color(0.10, 0.11, 0.27, 0.92)
const GLASS := Color(0.10, 0.11, 0.27, 0.78)      # on the ride, the street shows through
const AWAKE := 3.0                               # seconds the buttons stay after the mouse was moved
const RED := Color("ff3b4e")
const SOFT := Color("b9c4ff")
const MENU_WIDE := 484.0
var sensor_menu := preload("res://scripts/sensor_menu.gd").new()
var wardrobe := preload("res://scripts/wardrobe.gd").new()
var outfit_button := Button.new()
var progress_page := preload("res://scripts/progress_page.gd").new()
var explorer_page := preload("res://scripts/explorer_page.gd").new()
var ride_page := preload("res://scripts/ride_page.gd").new()
var plan_page := preload("res://scripts/plan_page.gd").new()
var workout_page := preload("res://scripts/workout_page.gd").new()
var routes_page := preload("res://scripts/routes_page.gd").new()
var routes_button := Button.new()
var own_button := Button.new()
var first_steps := FirstSteps.new()
var curtain := ColorRect.new()         # while a route is loading
var tabs: Array[ScrollContainer] = []
var tab_buttons: Array[Button] = []
var again_button := Button.new()       # the last ride once more
var fly_button: Button
var graphics_pick := OptionButton.new()
var rate_pick := OptionButton.new()
var full := CheckButton.new()
var large := CheckButton.new()
var first_button := Button.new()
var pictures_button := Button.new()
var look_button: Button
var progress_button := Button.new()
var daily_line := _label("", 15, Color("ffd76a"))
var race: Race
var race_button := Button.new()
var seasons := OptionButton.new()
var lengths := OptionButton.new()
var efforts := OptionButton.new()
var ride_plan := VBoxContainer.new()
var length_box: HBoxContainer
var auto_rest := CheckButton.new()
var spoken := CheckButton.new()
var language := OptionButton.new()     # of everything that can be read
var tongue := OptionButton.new()       # the language of the spoken cues
var drink := CheckButton.new()
var pulse_limit := SpinBox.new()
var rescue := ConfirmationDialog.new()
var turn_keys := HBoxContainer.new()
var quarry := ""                      # what the interval chases, and how far it is
var explorer_button := Button.new()
var accept_button: Button            # takes over what an FTP test has found

var menu := Control.new()
var ride := Control.new()
var dialog := Control.new()
var tiles := {}
const DEFAULT_ZONES := {"power": [100, 150, 200, 250], "heart": [110, 130, 150, 170]}
const ZONE_COLORS := [Color("81caff"), Color("56e6a3"), Color("ffdb65"), Color("ff9956"), Color("ff6474")]
var zones := DEFAULT_ZONES.duplicate(true)
var zone_dialog := ConfirmationDialog.new()
var zone_fields := {}
var zone_error := _label("", 15, Color("ff8995"))
var zone_bars := {}
var routes := OptionButton.new()
var start_at := LineEdit.new()
var offers := PanelContainer.new()       # places that fit what is typed there
var suggest := Callable()                # text -> names
var streets := StreetMap.new()
var turns := HBoxContainer.new()
var turns_box: PanelContainer
var turns_info := _label("", 14)
var roam_keys: Button
var route_info := _label("", 15)
var menu_profile := ProfileView.new()
var riders := OptionButton.new()
var rider_name := LineEdit.new()
var add_rider := Button.new()
var own_name := LineEdit.new()          # of whoever rides now
var rename_rider := Button.new()
var delete_rider := Button.new()
var goodbye := ConfirmationDialog.new()
var rider_note := _note("")
var real := CheckButton.new()
var bikes := {}                         # id -> its card with the picture
var bike_name := _label("", 17)
var figures := OptionButton.new()
var weight := SpinBox.new()
var ftp := SpinBox.new()
var choose_pace := Button.new()
var follow := Button.new()
var sprint := Button.new()
var pace_info := _label("", 15)
var meeting_place := HBoxContainer.new()
var meeting_title := _label("", 26)
var meeting_text := _label("", 14)
var meeting_bar := ProgressBar.new()
var _meeting_shown := false
var _meeting_tween: Tween
var controls: Array[Control] = []                # only there while the mouse is in use
var awake := 0.0
var slider_awake := 0.0
var slider_wanted := false
var start_button: Button
var volume := HSlider.new()
var radio := Radio.new()
var radio_button: Button
var station := _label("", 15, Color("b9c4ff"))        # what the radio is tuned to
var times := OptionButton.new()
var workouts := OptionButton.new()
var workout: Workout                        # the one going on, or null
var slipstream := 0.0
var watts := 0.0
var shaking := CheckButton.new()
var profile := ProfileView.new()
var map := ProfileView.new()
var progress := _label("", 14)
var sensor_status := _label("", 14)
var place := _label("", 14)
var place_box: PanelContainer
var left_box := VBoxContainer.new()
var cue := _label("", 17)
var cue_box: PanelContainer
var slider := HSlider.new()
var slider_box: PanelContainer
var profile_box: PanelContainer
var dialog_title := _label("", 36)
var dialog_text := _label("", 17)
var facts := GridContainer.new()
var gold := _label("", 18, Color("ffd76a"))
var picture := TextureRect.new()
var picture_text := _label("", 14, SOFT)
var picture_side: Control
var resume_button: Button
var end_button: Button
var menu_button: Button
var save_button: Button
var files := FileDialog.new()


func _init() -> void:
	for page: Control in [ride, menu, dialog]:
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.theme = _theme()
		add_child(page)
	_build_curtain()
	_build_menu()
	_build_ride()
	_build_dialog()
	first_steps.theme = menu.theme
	add_child(first_steps)
	sensor_menu.theme = menu.theme
	add_child(sensor_menu)
	wardrobe.theme = menu.theme
	add_child(wardrobe)
	for page: Control in [progress_page, explorer_page, ride_page, plan_page, workout_page, routes_page]:
		page.theme = menu.theme
		add_child(page)
	rescue.title = "Unfinished ride"
	rescue.ok_button_text = "Go on riding"
	rescue.cancel_button_text = "Only save it"
	rescue.add_theme_stylebox_override("panel", _box(Color("171c44")))
	rescue.theme = menu.theme
	add_child(rescue)
	radio.theme = menu.theme
	add_child(radio)
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	files.use_native_dialog = true
	files.filters = ["*.gpx,*.GPX;GPX tracks"]
	files.title = "Open a GPX track"
	files.size = Vector2i(900, 600)
	files.file_selected.connect(func(p): route_picked.emit(p))
	add_child(files)


# --- look

static func _box(c: Color, skew := 0.0, underline := Color.TRANSPARENT) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.skew = Vector2(skew, 0)
	b.set_content_margin_all(10)
	b.content_margin_left = 16
	b.content_margin_right = 16
	if underline.a > 0:
		b.border_width_bottom = 5
		b.border_color = underline
	return b


func _theme() -> Theme:
	var bold := FontVariation.new()
	ThemeDB.fallback_font.fallbacks = [preload("res://fonts/arrows.ttf")] as Array[Font]     # also for the signs in the world
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.6
	var t := Theme.new()
	t.default_font = bold
	t.default_font_size = 17
	var focus := _box(Color.TRANSPARENT, 0.12)
	focus.draw_center = false
	focus.set_border_width_all(3)
	focus.border_color = Color("8fd0ff")
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, _box(Color("2a3170"), 0.12))
		t.set_stylebox("hover", type, _box(Color("3b459a"), 0.12))
		t.set_stylebox("pressed", type, _box(Color("1c2150"), 0.12))
		t.set_stylebox("disabled", type, _box(Color("23264a"), 0.12))
		t.set_stylebox("focus", type, focus)
	var line := _box(Color("1c2150"))
	line.set_content_margin_all(8)
	t.set_stylebox("normal", "LineEdit", line)
	for type in ["LineEdit", "CheckButton", "HSlider"]:
		var frame: StyleBoxFlat = focus.duplicate()
		frame.skew = Vector2.ZERO
		if type == "CheckButton": frame.set_expand_margin_all(-2.0)
		t.set_stylebox("focus", type, frame)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var flat := _box(Color("2a3170") if "hover" in state else Color(0.16, 0.19, 0.44, 0.45))
		flat.set_content_margin_all(7)
		flat.content_margin_left = 12
		t.set_stylebox(state, "CheckButton", flat)
	t.set_font_size("font_size", "TooltipLabel", 16)
	var frame := _box(Color("171c44"))              # of the small windows
	frame.set_border_width_all(2)
	frame.border_color = Color("5a64b8")
	frame.set_expand_margin_all(4)
	frame.expand_margin_top = 34
	for state in ["embedded_border", "embedded_unfocused_border"]: t.set_stylebox(state, "Window", frame)
	t.set_constant("title_height", "Window", 32)
	t.set_font_size("title_font_size", "Window", 18)
	return t


static func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, action: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	if main:
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_stylebox_override("normal", _box(RED, 0.12))
		b.add_theme_stylebox_override("hover", _box(Color("ff6474"), 0.12))
	return b


static func _panel(style: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	return p


# --- screens

func _build_menu() -> void:
	var style := _box(NAVY)
	style.set_content_margin_all(24)
	style.content_margin_bottom = 20
	var panel := _panel(style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size.x = MENU_WIDE
	menu.add_child(panel)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 10)
	panel.add_child(frame)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(_label("RHEINWATT", 34))
	riders.clip_text = true
	riders.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	riders.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riders.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riders.tooltip_text = "Who is riding"
	top.add_child(riders)
	frame.add_child(top)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 6)
	frame.add_child(strip)
	var one := ButtonGroup.new()
	for name: String in ["Ride", "Rider and bike", "Settings"]:
		var b := Button.new()
		b.text = name
		b.toggle_mode = true
		b.button_group = one
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", _tab(Color.TRANSPARENT))
		b.add_theme_stylebox_override("hover", _tab(Color("5a64b8")))
		for state in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(state, _tab(RED))
		b.add_theme_color_override("font_color", Color("b9c4ff"))
		var i := tab_buttons.size()
		b.pressed.connect(func() -> void: show_tab(i))
		strip.add_child(b)
		tab_buttons.append(b)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		frame.add_child(scroll)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 9)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(col)
		tabs.append(scroll)
		[_build_ride_tab, _build_rider_tab, _build_settings_tab][i].call(col)
	again_button.clip_text = true
	again_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	again_button.custom_minimum_size.x = 210
	again_button.add_theme_font_size_override("font_size", 14)
	again_button.tooltip_text = "The route, length, effort and workout of your last ride"
	again_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	again_button.visible = false
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 10)
	go.add_child(again_button)
	start_button = _button("RIDE", func(): start_pressed.emit(), true)
	start_button.custom_minimum_size.y = 54
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.add_child(start_button)
	frame.add_child(go)
	_build_zones()
	show_tab(0)


## Covers the street until all of it is there.
func _build_curtain() -> void:
	curtain.color = Color("171c44")
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := _label("Loading the map …", 24, SOFT)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.offset_left = MENU_WIDE
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.theme = menu.theme
	curtain.add_child(text)
	curtain.hide()
	add_child(curtain)
	move_child(curtain, 0)


## The curtain falls at once and rises softly.
func show_loading(on: bool) -> void:
	if on:
		curtain.modulate.a = 1.0
		curtain.show()
	elif curtain.visible:
		start_button.text = "RIDE"
		var t := create_tween()
		t.tween_property(curtain, "modulate:a", 0.0, 0.35)
		t.tween_callback(curtain.hide)


static func _tab(line: Color) -> StyleBoxFlat:
	var b := _box(Color.TRANSPARENT, 0.0, line if line.a > 0.0 else Color("2a3170"))
	b.set_content_margin_all(7)
	b.border_width_bottom = 4
	return b


## Which part of the menu shows: 0 ride, 1 rider and bike, 2 settings.
func show_tab(i: int) -> void:
	for k in tabs.size():
		tabs[k].visible = k == i
		tab_buttons[k].set_pressed_no_signal(k == i)


## A line of the menu: what it is about, and behind it what one can choose. The names all take the same room.
func _line(col: Control, text: String, what: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name := _label(text, 17)
	name.custom_minimum_size.x = 116
	row.add_child(name)
	for c: Control in what:
		if c is OptionButton:
			c.clip_text = true
			c.fit_to_longest_item = false
			c.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
	col.add_child(row)
	return row


## A number with a large minus and plus: the small arrows are hard to hit with sweaty hands.
static func stepper(field: SpinBox, step: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for icon in ["up", "down", "updown", "up_hover", "down_hover", "up_pressed", "down_pressed", "up_disabled", "down_disabled"]:
		field.add_theme_icon_override(icon, PlaceholderTexture2D.new())
	field.add_theme_constant_override("buttons_width", 0)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.select_all_on_focus = true
	field.custom_minimum_size.x = 100
	field.custom_arrow_step = step
	for way: float in [-1.0, 1.0]:
		var b := Button.new()
		b.text = "−" if way < 0.0 else "+"
		b.custom_minimum_size.x = 46
		b.pressed.connect(func() -> void: field.value += way * step)
		row.add_child(b)
		if way < 0.0: row.add_child(field)
	return row


## A field for halves: "7.5 min", in German "7,5 min", and it understands both when somebody types. A whole number stays one.
static func halves(field: SpinBox) -> void:
	var line := field.get_line_edit()
	var show := func() -> void:
		if not is_instance_valid(line) or line.is_editing(): return      # the page may be gone by now
		var text := Lang.comma(line.text.replace(".0", ""))
		if line.text != text: line.text = text
	var typed := [""]
	var take := func() -> void:
		var number: String = typed[0].replace(field.suffix, "").replace(",", ".").strip_edges()
		if typed[0] != "" and number.is_valid_float():
			line.text = number                       # the field itself reads only up to a comma
			field.value = number.to_float()
		typed[0] = ""
		show.call_deferred()
	line.text_changed.connect(func(text: String) -> void: typed[0] = text)
	line.text_submitted.connect(func(_t: String) -> void: take.call())
	line.editing_toggled.connect(func(on: bool) -> void:
		if on: typed[0] = line.text
		else: take.call())
	field.draw.connect(show)
	field.value_changed.connect(func(_v: float) -> void: show.call_deferred())


static func _note(text: String) -> Label:
	var l := _label(text, 15, SOFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## The list under the start field. The arrow keys go through it, Enter or a click takes a place.
func _build_offers() -> void:
	offers.top_level = true
	offers.z_index = 20
	offers.visible = false
	var box := StyleBoxFlat.new()
	box.bg_color = Color("232a63")
	box.border_color = SOFT
	box.set_border_width_all(1)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 8
	offers.add_theme_stylebox_override("panel", box)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	offers.add_child(list)
	start_at.add_child(offers)
	start_at.text_changed.connect(_offer)
	start_at.text_submitted.connect(func(_t: String) -> void: offers.hide())
	start_at.gui_input.connect(func(e: InputEvent) -> void:
		if not offers.visible: return
		if e.is_action_pressed("ui_down"):
			(offers.get_child(0).get_child(0) as Button).grab_focus()
			start_at.accept_event()
		elif e.is_action_pressed("ui_cancel"):
			offers.hide()
			start_at.accept_event())
	start_at.focus_exited.connect(_leave_offers, CONNECT_DEFERRED)
	start_at.visibility_changed.connect(func() -> void: if not start_at.is_visible_in_tree(): offers.hide())


func _leave_offers() -> void:
	var now := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if now == null or now != start_at and not offers.is_ancestor_of(now): offers.hide()


func _offer(text: String) -> void:
	var list: VBoxContainer = offers.get_child(0)
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	var found: PackedStringArray = suggest.call(text) if suggest.is_valid() else PackedStringArray()
	for name_ in found:
		var b := Button.new()
		b.text = name_
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size.y = 38
		b.pressed.connect(func() -> void:
			offers.hide()
			start_at.text = name_
			start_at.grab_focus()
			start_at.caret_column = name_.length()
			place_entered.emit(name_))
		b.focus_exited.connect(_leave_offers, CONNECT_DEFERRED)
		list.add_child(b)
	offers.visible = not found.is_empty()
	offers.size = Vector2(start_at.size.x, 0)
	offers.global_position = start_at.global_position + Vector2(0, start_at.size.y + 4)


func _build_ride_tab(col: VBoxContainer) -> void:
	daily_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(daily_line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	routes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	routes.clip_text = true
	routes.fit_to_longest_item = false
	routes.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	routes.tooltip_text = "Where to ride: free through the city, a tour, or a track of your own"
	routes.item_selected.connect(func(i): route_picked.emit(routes.get_item_metadata(i)))
	row.add_child(routes)
	routes_button.text = "On the map"
	routes_button.tooltip_text = "See where the routes go, open a GPX track of your own or delete one"
	row.add_child(routes_button)
	routes_page.open_button.pressed.connect(files.popup_centered)
	col.add_child(row)
	menu_profile.custom_minimum_size.y = 46
	col.add_child(menu_profile)
	start_at.placeholder_text = "Start: a street, a park, a sight or a map link"
	start_at.tooltip_text = "For example Luegallee, Volksgarten, Kaiserswerth, or a link copied from openstreetmap.org.\nPress Enter to go there."
	start_at.custom_minimum_size.y = 46
	start_at.visible = false
	start_at.text_submitted.connect(func(t): place_entered.emit(t))
	col.add_child(start_at)
	_build_offers()
	route_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	route_info.custom_minimum_size.y = 46
	col.add_child(route_info)
	ride_plan.add_theme_constant_override("separation", 9)
	lengths.tooltip_text = "How far the tour goes. It always ends where it began."
	lengths.item_selected.connect(func(i: int) -> void: length_picked.emit(lengths.get_item_id(i)))
	length_box = _line(ride_plan, "Length", [lengths])
	efforts.add_item("As I like")
	efforts.set_item_metadata(0, "")
	for id: String in Tours.EFFORTS:
		efforts.add_item(Tours.EFFORTS[id][0])
		efforts.set_item_metadata(-1, id)
		efforts.set_item_tooltip(-1, Tours.EFFORTS[id][1])
	efforts.tooltip_text = "Spreads targets from your FTP over the route, hard pieces where the road goes up or runs straight."
	efforts.item_selected.connect(func(i: int) -> void: effort_picked.emit(efforts.get_item_metadata(i)))
	_line(ride_plan, "Effort", [efforts])
	col.add_child(ride_plan)
	fill_workouts()
	workouts.tooltip_text = "Targets follow your FTP. The game shows and says them; on a bike with a lever you set the resistance yourself."
	own_button.text = "Own"
	own_button.tooltip_text = "Make your own workouts, or bring .zwo files along"
	_line(col, "Workout", [workouts, own_button])
	real.text = "Real surroundings (OpenStreetMap)"
	real.tooltip_text = "Downloads buildings, woods, water and roads along the route.\nThis sends the route's position to the public server overpass-api.de."
	real.toggled.connect(func(on): real_toggled.emit(on))
	col.add_child(real)
	sensor_menu.summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line(col, "Sensors", [sensor_menu.summary])
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 8)
	progress_button.text = "Progress"
	progress_button.tooltip_text = "What to ride today, your weeks and your best power"
	explorer_button.text = "Explorer map"
	explorer_button.tooltip_text = "The streets you have ridden and the landmarks you have been to"
	fly_button = _button("Fly  (F3)", func(): fly_pressed.emit())
	fly_button.tooltip_text = "Look at the map from the air, also during a ride: free camera with coordinates and the rideable streets in colour"
	for b: Button in [progress_button, explorer_button, fly_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pages.add_child(b)
	col.add_child(pages)


func _build_rider_tab(col: VBoxContainer) -> void:
	weight.min_value = 30
	weight.max_value = 200
	weight.value = 75
	weight.suffix = "kg"
	weight.tooltip_text = "Your weight decides how fast you climb."
	_line(col, "Weight", [stepper(weight, 1.0)])
	ftp.min_value = 30
	ftp.max_value = 600
	ftp.value = 200
	ftp.suffix = "W"
	ftp.tooltip_text = "Functional threshold power sets the pace and sprint targets for this rider."
	var zones_button := _button("Training zones", _edit_zones)
	zones_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zones_button.tooltip_text = "The colours of power and pulse, and a limit for your pulse"
	_line(col, "FTP", [stepper(ftp, 5.0)])
	col.add_child(_note("The power you can hold for about an hour. All targets follow it. The workout “FTP test, ramp” finds yours."))
	_line(col, "Zones", [zones_button])
	_line(col, "Bike", [bike_name])
	var cards := GridContainer.new()
	cards.columns = 3
	for g: String in ["h_separation", "v_separation"]: cards.add_theme_constant_override(g, 6)
	for id: String in BikeKit.BIKES:
		var b := Button.new()
		b.toggle_mode = true
		b.icon = load("res://models/bike_%s.webp" % id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.y = 86
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = BikeKit.BIKES[id].name
		for state: Array in [["normal", "2a3170", 0], ["hover", "3b459a", 0], ["pressed", "4a55b5", 3], ["hover_pressed", "4a55b5", 3]]:
			var box := _box(Color(state[1]))
			box.set_content_margin_all(3)
			box.set_border_width_all(state[2])
			box.border_color = RED
			b.add_theme_stylebox_override(state[0], box)
		b.pressed.connect(func() -> void:
			show_bike(id)
			bike_picked.emit(id))
		cards.add_child(b)
		bikes[id] = b
	col.add_child(cards)
	for id: String in RiderKit.RIDERS:
		figures.add_item(RiderKit.RIDERS[id].name)
		figures.set_item_metadata(-1, id)
	figures.item_selected.connect(func(i): figure_picked.emit(figures.get_item_metadata(i)))
	outfit_button.text = "Outfit"
	outfit_button.tooltip_text = "Hair, eyes, glasses, helmet, jersey, bibs, gloves, shoes, bar tape, bottles and neon lights, and their colours"
	_line(col, "Figure", [figures, outfit_button])
	own_name.max_length = 24
	own_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	own_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	own_name.text_changed.connect(func(_t: String) -> void: _name_typed())
	rename_rider.text = "Rename"
	delete_rider.text = "Delete"
	_line(col, "Name", [own_name])
	for b: Button in [rename_rider, delete_rider]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line(col, "", [rename_rider, delete_rider])
	rider_note.hide()
	col.add_child(rider_note)
	goodbye.title = "Delete a rider"
	goodbye.ok_button_text = "Delete"
	goodbye.cancel_button_text = "Keep"
	goodbye.add_theme_stylebox_override("panel", _box(Color("171c44")))
	menu.add_child(goodbye)
	col.add_child(_heading("SOMEBODY ELSE"))
	rider_name.placeholder_text = "Name of a new rider"
	rider_name.max_length = 24
	rider_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_rider.text = "Add"
	var account := HBoxContainer.new()
	account.add_theme_constant_override("separation", 10)
	account.add_child(rider_name)
	account.add_child(add_rider)
	col.add_child(account)
	col.add_child(_note("Every rider has their own sensors, FTP, bike, outfit and rides."))


func show_bike(id: String) -> void:
	bike_name.text = BikeKit.BIKES[id].name
	for b: String in bikes: bikes[b].set_pressed_no_signal(b == id)


## Shows whose page this is. The last rider can't be deleted.
func show_rider(name: String, alone: bool) -> void:
	own_name.text = Lang.t(name)
	own_name.set_meta("now", own_name.text)
	delete_rider.disabled = alone
	delete_rider.tooltip_text = "Somebody has to ride: add another rider first" if alone else "Takes this rider out of the game"
	_name_typed()


func say_rider(text: String) -> void:
	rider_note.text = text
	rider_note.show()


func _name_typed() -> void:
	rider_note.hide()
	rename_rider.disabled = own_name.text.strip_edges() in ["", own_name.get_meta("now", "")]


func _build_settings_tab(col: VBoxContainer) -> void:
	for id: String in Lang.ALL:
		language.add_item(Lang.ALL[id])
		language.set_item_metadata(-1, id)
	language.tooltip_text = "Language"
	_line(col, "Language", [language])
	col.add_child(_heading("PICTURE"))
	for id: String in Daylight.MODES:
		times.add_item(Daylight.MODES[id])
		times.set_item_metadata(-1, id)
	times.tooltip_text = "L goes to the next one during a ride."
	_line(col, "Time of day", [times])
	for id: String in Weather.MODES:
		seasons.add_item(Weather.MODES[id])
		seasons.set_item_metadata(-1, id)
	seasons.tooltip_text = "K goes to the next one during a ride. Rain and snow do not make you slower."
	_line(col, "Season", [seasons])
	for id: String in Graphics.LEVELS:
		graphics_pick.add_item(Graphics.LEVELS[id])
		graphics_pick.set_item_metadata(-1, id)
	graphics_pick.tooltip_text = "How far the land is drawn, how fine the shadows and edges are. Automatic goes a step down when the picture jerks."
	_line(col, "Graphics", [graphics_pick])
	for id: String in Graphics.RATES:
		rate_pick.add_item(Graphics.RATES[id])
		rate_pick.set_item_metadata(-1, id)
	rate_pick.tooltip_text = "How many pictures a second are drawn while you ride. Fewer keep a laptop cooler and its fan quieter.\nIn the menu and in a pause there are always fewer."
	_line(col, "Pictures", [rate_pick])
	full.text = "Full screen  (F11)"
	large.text = "Large numbers while riding"
	large.tooltip_text = "Power, cadence and pulse half as large again, for a screen that stands further away"
	shaking.text = "Rough roads shake"
	shaking.tooltip_text = "Stones and gravel shake the first-person view a little."
	for b: CheckButton in [full, large, shaking]: col.add_child(b)
	shaking.button_pressed = true
	large.toggled.connect(func(yes: bool) -> void: size_tiles(1.5 if yes else 1.0))
	col.add_child(_heading("SOUND"))
	volume.max_value = 100
	volume.step = 5
	volume.value = 70
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume.custom_minimum_size.y = 34
	volume.tooltip_text = "M switches the sound off and on during a ride."
	_line(col, "Sound", [volume])
	radio_button = _button("Radio  (T)", func() -> void: radio.open(not radio.visible))
	radio_button.tooltip_text = "Music that follows your ride: the beat your cadence, the arrangement your watts, or both the workout.\nDuring a ride T opens the radio, N goes to the next track and Shift+N to the next station."
	station.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	station.clip_text = true
	station.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line(col, "Music", [radio_button, station])
	spoken.text = "Spoken cues"
	spoken.tooltip_text = "Says intervals, climbs and pauses aloud."
	for id in Voice.recorded():
		tongue.add_item(Voice.LANGUAGES[id])
		tongue.set_item_metadata(-1, id)
	tongue.tooltip_text = "The language of the spoken cues"
	col.add_child(spoken)
	_line(col, "Voice", [tongue])
	col.add_child(_heading("ON THE WAY"))
	auto_rest.text = "Pause when I stop"
	auto_rest.tooltip_text = "Clock and workout wait while nobody pedals. Rolling downhill still counts as riding.\nNot with simulated power, and not in a race."
	drink.text = "Drink reminder"
	drink.tooltip_text = "Every 15 minutes"
	for b: CheckButton in [spoken, auto_rest, drink]: b.button_pressed = true
	for b: CheckButton in [auto_rest, drink]: col.add_child(b)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 8)
	first_button.text = "First steps"
	first_button.tooltip_text = "Language, weight, FTP and sensors, one after the other"
	pictures_button.text = "My pictures"
	pictures_button.tooltip_text = "Opens the folder with the pictures of your rides and those taken with F12"
	for b: Button in [first_button, pictures_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.add_child(b)
	col.add_child(more)


## The built-in workouts and the rider's own.
func fill_workouts(pick := "") -> void:
	workouts.clear()
	workouts.add_item("None, just ride")
	workouts.set_item_metadata(0, "")
	for id: String in Array(OwnWorkouts.ids()) + Workout.LIST.keys():
		var e := Workout.entry(id)
		if e.is_empty(): continue
		workouts.add_item(e[0])
		workouts.set_item_metadata(-1, id)
		workouts.set_item_tooltip(-1, e[1])
	choose_workout(pick)


## One that the training plan has made is not in the list yet.
func choose_workout(id: String) -> void:
	var e := Workout.entry(id)
	if not e.is_empty() and not range(workouts.item_count).any(func(i: int) -> bool: return workouts.get_item_metadata(i) == id):
		workouts.add_item(e[0])
		workouts.set_item_metadata(-1, id)
		workouts.set_item_tooltip(-1, e[1])
	select(workouts, id)


## Nothing of the world can be seen.
func covered() -> bool:
	return [progress_page, ride_page, plan_page, workout_page].any(func(p: Node) -> bool: return p.visible)


## The land behind need not be drawn. The explorer map covers it too, but shows the line about the map data.
func hidden_world() -> bool:
	return covered() or explorer_page.visible or routes_page.visible


## A page that covers everything is open.
func page_open() -> bool:
	return [first_steps, progress_page, explorer_page, routes_page, ride_page, plan_page, workout_page, sensor_menu, wardrobe].any(func(p: Node) -> bool: return p.visible)


func _build_zones() -> void:
	zone_dialog.title = "Training zones"
	zone_dialog.add_theme_stylebox_override("panel", _box(Color("171c44")))
	zone_dialog.ok_button_text = "Save"
	zone_dialog.dialog_hide_on_ok = false
	zone_dialog.confirmed.connect(_save_zones)
	menu.add_child(zone_dialog)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	zone_dialog.add_child(col)
	col.add_child(_label("Enter the first value of each zone. Zone 1 covers lower values.", 16))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	col.add_child(grid)
	grid.add_child(Control.new())
	for i in range(1, 5):
		grid.add_child(_label("Z%d" % (i + 1), 16, ZONE_COLORS[i]))
	for key in DEFAULT_ZONES:
		grid.add_child(_label("Power (W)" if key == "power" else "Heart rate (bpm)", 16))
		zone_fields[key] = []
		for i in 4:
			var field := LineEdit.new()
			field.custom_minimum_size.x = 78
			field.max_length = 4
			field.select_all_on_focus = true
			grid.add_child(field)
			zone_fields[key].append(field)
	var own := _button("Power zones from the FTP", func():
		var new := zones_of(ftp.value)
		for i in 4: zone_fields.power[i].text = str(new[i]))
	own.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(own)
	var limit := HBoxContainer.new()
	limit.add_theme_constant_override("separation", 12)
	limit.add_child(_label("Tell me when my pulse goes above", 16))
	pulse_limit.max_value = 230
	pulse_limit.suffix = "bpm"
	pulse_limit.tooltip_text = "0 is off. Your own choice: ask a doctor if you have a reason to be careful."
	limit.add_child(stepper(pulse_limit, 5.0))
	limit.add_child(_label("(0 is off)", 16))
	col.add_child(limit)
	col.add_child(zone_error)


func _edit_zones() -> void:
	zone_error.text = ""
	for key in zone_fields:
		for i in 4:
			zone_fields[key][i].text = str(zones[key][i])
	zone_dialog.popup_centered()


func _save_zones() -> void:
	var edited := {}
	for key in zone_fields:
		var last := 0
		edited[key] = []
		for field: LineEdit in zone_fields[key]:
			if not field.text.is_valid_int() or field.text.to_int() <= last:
				zone_error.text = "Use positive whole numbers that increase from left to right."
				field.grab_focus()
				return
			last = field.text.to_int()
			edited[key].append(last)
	zones = edited
	zone_dialog.hide()
	zones_changed.emit()


## Five zones as shares of the FTP.
static func zones_of(watts: float) -> Array:
	return [0.56, 0.76, 0.91, 1.06].map(func(x: float) -> int: return roundi(watts * x))


func _heading(text: String) -> Label:
	return _label(text, 14, Color("8fd0ff"))


## The numbers at the top left, larger or smaller.
func size_tiles(by: float) -> void:
	for key: String in tiles:
		var value: Label = tiles[key][0]
		value.add_theme_font_size_override("font_size", roundi(24 * by))
		(value.get_parent().get_child(1) as Label).add_theme_font_size_override("font_size", roundi(13 * by))
		value.get_parent().get_parent().custom_minimum_size.x = 80.0 * by
	place_box.position.y = 26.0 + 46.0 * by
	left_box.position.y = 58.0 + 46.0 * by
	meeting_place.offset_left = 20.0 + 440.0 * by


func _build_ride() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(20, 14)
	row.add_theme_constant_override("separation", 6)
	ride.add_child(row)
	for t in [["power", "W"], ["cadence", "rpm"], ["heart", "bpm"], ["speed", "km/h"], ["gradient", "%"]]:
		var style := _box(GLASS, 0.18, RED)
		style.set_content_margin_all(4)
		style.border_width_bottom = 3
		var p := _panel(style)
		p.custom_minimum_size.x = 80
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -5)
		var value := _label("--", 24)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var unit := _label(t[1], 12, Color("b9c4ff"))
		unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(value)
		col.add_child(unit)
		p.add_child(col)
		row.add_child(p)
		tiles[t[0]] = [value, style]
		if t[0] in zones:
			style.border_color = Color.TRANSPARENT
			var bar := HBoxContainer.new()
			bar.add_theme_constant_override("separation", 3)
			bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			bar.offset_top = 3
			bar.offset_bottom = 6
			bar.offset_left = 2
			bar.offset_right = -4
			for i in ZONE_COLORS.size():
				var step := ColorRect.new()
				step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bar.add_child(step)
			unit.add_child(bar)
			zone_bars[t[0]] = {bar = bar, unit = unit, caption = unit.text, active = -2}

	place_box = _panel(_slim(_box(Color("2456c9", 0.85), 0.18)))
	place_box.position = Vector2(20, 72)
	place_box.visible = false
	place_box.add_child(place)
	ride.add_child(place_box)
	var left := left_box
	left.position = Vector2(20, 104)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ride.add_child(left)
	sensor_status.add_theme_constant_override("outline_size", 8)
	sensor_status.add_theme_color_override("font_outline_color", Color("171329"))
	left.add_child(sensor_status)
	sensor_status.visible = false

	var side := VBoxContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side.position += Vector2(-20, 14)
	side.add_theme_constant_override("separation", 8)
	ride.add_child(side)
	var map_style := _box(GLASS)
	map_style.set_content_margin_all(5)
	var map_box := _panel(map_style)
	map.from_above = true
	map.custom_minimum_size = Vector2(130, 115)
	map_box.add_child(map)
	streets.custom_minimum_size = Vector2(130, 130)
	streets.clip_contents = true
	map_box.add_child(streets)
	side.add_child(map_box)
	for b in [_button("View  (V)", func(): view_pressed.emit()), _button("Pause  (Space)", func(): pause_pressed.emit())]:
		b.focus_mode = Control.FOCUS_NONE   # space must not press it twice
		side.add_child(b)
		controls.append(b)

	roam_keys = _button("Turn round  (B)", func(): turned_back.emit())
	roam_keys.focus_mode = Control.FOCUS_NONE
	var keys := HBoxContainer.new()             # in a box of its own: hidden on a route in any case
	keys.alignment = BoxContainer.ALIGNMENT_END
	roam_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.add_child(roam_keys)
	side.add_child(keys)
	controls.append(keys)
	var backing := _slim(_box(GLASS, 0.18))
	turns_box = _panel(backing)
	turns_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 8)
	turns.add_theme_constant_override("separation", 3)
	both.add_child(turns)
	both.add_child(turns_info)
	turns_box.add_child(both)
	turns_box.visible = false
	left.add_child(turns_box)

	cue_box = _panel(_slim(_box(RED, 0.18)))
	cue_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cue_box.add_child(cue)
	left.add_child(cue_box)
	_build_meeting()

	radio.card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	radio.card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	radio.card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	radio.card.position += Vector2(-20, -152)
	ride.add_child(radio.card)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_left = 20
	bottom.offset_right = -20
	bottom.offset_bottom = -12
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ride.add_child(bottom)
	slider_box = _panel(_box(NAVY))
	slider_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	var s := HBoxContainer.new()
	s.add_theme_constant_override("separation", 14)
	s.add_child(_label("Power  (Up / Down)", 15))
	slider.max_value = 500
	slider.step = 5
	slider.custom_minimum_size.x = 170
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v):
		slider_awake = 1.5
		power_changed.emit(v))
	s.add_child(slider)
	slider_box.add_child(s)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	var group := _panel(_box(NAVY))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 9)
	race_button.text = "Race  (E)"
	race_button.tooltip_text = "4 km against eight others"
	race_button.pressed.connect(func(): race_wanted.emit())
	for way: int in [-1, 1]:
		var b := _button("Easier  (-)" if way < 0 else "Harder  (+)", func() -> void: turn_wanted.emit(way))
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		turn_keys.add_child(b)
	turn_keys.visible = false
	buttons.add_child(turn_keys)
	for button in [choose_pace, follow, sprint, race_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 15)
		buttons.add_child(button)
	buttons.add_child(pace_info)
	group.add_child(buttons)
	actions.add_child(group)
	controls.append(group)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_spacer(false)
	actions.add_child(slider_box)
	bottom.add_child(actions)
	profile_box = _panel(_clear())
	profile_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	profile_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	progress.add_theme_constant_override("outline_size", 7)
	progress.add_theme_color_override("font_outline_color", Color("171329"))
	col.add_child(progress)
	profile.custom_minimum_size = Vector2(260, 36)
	col.add_child(profile)
	profile_box.add_child(col)
	bottom.add_child(profile_box)
	for c in controls + [slider_box] as Array[Control]:
		c.visible = false
		c.modulate.a = 0.0


static func _slim(b: StyleBoxFlat) -> StyleBoxFlat:
	b.set_content_margin_all(3)
	b.content_margin_left = 10
	b.content_margin_right = 10
	return b


static func _clear() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		wake()


## Shows the buttons for a moment.
func wake() -> void:
	awake = AWAKE


func _process(dt: float) -> void:
	if not ride.visible or dialog.visible:
		return
	awake -= dt
	slider_awake -= dt
	for c in controls:
		_fade(c, awake > 0.0, dt)
	_fade(slider_box, slider_wanted and maxf(awake, slider_awake) > 0.0, dt)


static func _fade(c: Control, on: bool, dt: float) -> void:
	c.modulate.a = move_toward(c.modulate.a, 1.0 if on else 0.0, dt * 5.0)
	c.visible = c.modulate.a > 0.0


func show_pace(group, mode: String, can_sprint: bool) -> void:
	var i: int = group.selected
	var pace := roundi(group.PACE[i] * 100)
	var challenge := roundi(100.0 * group.challenge() / group.ftp)
	choose_pace.text = Lang.t("Lv %d  ·  %s  ·  %d%%  (R)", [i + 1, group.NAMES[i], pace])
	choose_pace.tooltip_text = Lang.t("Level %d of %d  ·  Follow at %d%% FTP  ·  Sprint against %d%% FTP\nSelect the next cyclist (R)", [i + 1, group.NAMES.size(), pace, challenge])
	choose_pace.add_theme_color_override("font_color", group.COLORS[i])
	choose_pace.add_theme_color_override("font_disabled_color", group.COLORS[i])
	var alone: bool = group.stage == group.Stage.ALONE
	var here: bool = group.stage == group.Stage.MEETING
	choose_pace.disabled = group.quiet or not alone and group.stage != group.Stage.PARTING
	follow.disabled = group.racing or not here and (not alone or group.quiet)      # nobody comes during a workout
	follow.text = Lang.t("Call %s  (F)", group.NAMES[i]) if not here else "Leave  (F)" if group.following else Lang.t("Follow  ·  %d W  (F)", group.target())
	sprint.visible = here
	sprint.text = "Cancel  (S)" if group.racing else Lang.t("Sprint  ·  %d W  (S)", group.challenge())
	sprint.disabled = not can_sprint and not group.racing
	sprint.tooltip_text = Lang.t("15 seconds against %s at %d%% FTP", [group.NAMES[i], challenge])
	pace_info.text = ""
	if group.following:
		pace_info.text = "%s  ·  %d W" % [mode, group.target()]
	pace_info.visible = false                    # the card says it
	slider_wanted = mode == "Sim ERG" and not group.following and workout == null
	race_button.text = "Stop the race  (E)" if race.on else "Race  (E)"
	turn_keys.visible = workout != null and not workout.id in ["ramp", "twenty"]
	race_button.visible = not turn_keys.visible
	race_button.disabled = workout != null or group.racing or group.following
	if race.on:
		follow.disabled = true
		sprint.visible = false
	_show_meeting(group)


## The card for a meeting: who is there, what they say, and how it goes.
func _show_meeting(group) -> void:
	var i: int = group.selected
	var many: bool = group.crew.size() > 1
	var title := ""
	var text := ""
	var left := 0.0
	var tone: Color = group.COLORS[i]
	match -2 if race.on or race.linger > 5.0 else group.stage if workout == null else -1:
		-2:
			tone = Color("ffd76a")
			if not race.on:
				title = race.result.get_slice("  ·  ", 0)
				text = race.result.get_slice("  ·  ", 1) if "  ·  " in race.result else ""
			elif race.countdown > 0.0:
				title = Lang.t("Race!   %d", ceili(race.countdown))
				text = Lang.t("%.1f km against eight others     E  stop", (race.left / 1000.0))
			else:
				title = Lang.t("%s of %d", [Race.nth(race.place_now), race.riders.size() + 1])
				text = Lang.t("%.1f km to go", (race.left / 1000.0)) if race.left > 1000.0 else Lang.t("%d m to go", maxi(roundi(race.left / 10.0) * 10, 0))
				if slipstream > 0.03: text += Lang.t("     Slipstream  -%d %% wind", roundi(slipstream * 100.0))
				left = clampf(race.left / Race.LONG, 0.0, 1.0)
		-1:
			title = workout.title()
			text = workout.note(watts)
			if quarry != "": title += "     " + quarry
			left = 1.0 - workout.gone / workout.steps[workout.index][1]
			tone = ZONE_COLORS[clampi(roundi((float(workout.target()) / workout.ftp - 0.45) / 0.18), 0, 4)]
		group.Stage.AHEAD:
			title = "Three riders ahead" if many else Lang.t("%s is up ahead", group.NAMES[i])
			text = Lang.t("%d m   ·   level %d of %d", [roundi(group.gaps[i]), i + 1, group.NAMES.size()])
		group.Stage.MEETING:
			if group.racing and group.lining_up:
				title = "Sprint!"
				text = Lang.t("Catch up   %.0f m", group.gaps[i])
			elif group.racing and group.countdown > 0.0:
				title = str(ceili(group.countdown))
				text = "Get ready     S  cancel"
			elif group.racing:
				title = Lang.t("%+.1f m", group.margin)
				text = "You lead" if group.margin > 0.05 else Lang.t("%s leads", group.NAMES[i]) if group.margin < -0.05 else "Side by side"
				if group.shelter() > 0.03: text += Lang.t("     Slipstream  -%d %% wind", roundi(group.shelter() * 100.0))
				left = group.remaining / group.SECONDS
			elif group.result_time > 0.0:
				title = group.result.get_slice("  ·  ", 0)
				text = group.result.get_slice("  ·  ", 1) if "  ·  " in group.result else ""
			elif group.following:
				title = Lang.t("Following %s", group.NAMES[i])
				text = Lang.t("%s     F  leave     S  sprint", pace_info.text)
				if group.shelter() > 0.03: text = Lang.t("Slipstream  -%d %% wind     ", roundi(group.shelter() * 100.0)) + text
			else:
				title = "“%s”" % Lang.t(group.words)
				text = Lang.t("%s     F  follow  %d W     S  sprint  %d W%s     or ride on", ["Mika, Liv and Sam" if many else group.NAMES[i], group.target(), group.challenge(), "     E  race" if many else ""])
				left = 1.0 - group.waited / group.DECIDE
		group.Stage.PARTING:
			if group.waited < 4.0:
				title = "“%s”" % Lang.t(group.words)
				text = "Mika, Liv and Sam" if many else group.NAMES[i]
	meeting_title.text = title
	meeting_title.add_theme_font_size_override("font_size", 34 if group.racing and not group.lining_up else 16 if group.following else 21)
	meeting_text.text = text
	meeting_title.add_theme_color_override("font_color", tone)
	meeting_bar.modulate.a = 1.0 if left > 0.0 else 0.0
	meeting_bar.value = left
	(meeting_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = tone
	var wanted := title != ""
	if wanted == _meeting_shown:
		return
	_meeting_shown = wanted              # slides in from above and out again
	if _meeting_tween: _meeting_tween.kill()
	_meeting_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK if wanted else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if wanted else Tween.EASE_IN)
	_meeting_tween.tween_property(meeting_place, "offset_top", 14.0 if wanted else -40.0, 0.35)
	_meeting_tween.tween_property(meeting_place, "modulate:a", 1.0 if wanted else 0.0, 0.25)


func _build_meeting() -> void:
	meeting_place.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	meeting_place.offset_top = -40.0
	meeting_place.offset_left = 460.0          # between the numbers and the small map
	meeting_place.offset_right = -170.0
	meeting_place.modulate.a = 0.0
	meeting_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meeting_place.alignment = BoxContainer.ALIGNMENT_CENTER
	var card := _panel(_slim(_box(GLASS, 0.12)))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size.x = 260
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	for l: Label in [meeting_title, meeting_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	meeting_bar.max_value = 1.0
	meeting_bar.step = 0.0
	meeting_bar.show_percentage = false
	meeting_bar.custom_minimum_size.y = 3
	meeting_bar.add_theme_stylebox_override("background", StyleBoxFlat.new())
	(meeting_bar.get_theme_stylebox("background") as StyleBoxFlat).bg_color = Color("3a4180")
	meeting_bar.add_theme_stylebox_override("fill", StyleBoxFlat.new())
	col.add_child(meeting_bar)
	card.add_child(col)
	meeting_place.add_child(card)
	ride.add_child(meeting_place)


func _build_dialog() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.15, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(dim)
	var style := _box(NAVY, 0.0, RED)
	style.set_content_margin_all(30)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(centre)
	var panel := _panel(style)
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	col.add_child(dialog_title)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 28)
	col.add_child(both)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 540
	left.add_theme_constant_override("separation", 12)
	both.add_child(left)
	facts.columns = 4
	facts.add_theme_constant_override("h_separation", 26)
	facts.add_theme_constant_override("v_separation", 8)
	left.add_child(facts)
	for l: Label in [gold, dialog_text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(l)
	var right := VBoxContainer.new()
	both.add_child(right)
	picture.custom_minimum_size = Vector2(496, 279)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	right.add_child(picture)
	right.add_child(picture_text)
	picture_side = right
	accept_button = _button("", func(): ftp_accepted.emit(), true)
	accept_button.visible = false
	col.add_child(accept_button)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	resume_button = _button("Resume", func(): resume_pressed.emit(), true)
	resume_button.custom_minimum_size.x = 180
	menu_button = _button("Back to menu", func(): menu_pressed.emit())
	end_button = _button("End the ride", func(): end_pressed.emit())
	end_button.tooltip_text = "Saves the ride and shows how it was"
	look_button = _button("Look at this ride", func(): look_wanted.emit())
	save_button = _button("Try to save again", func(): save_wanted.emit(), true)
	save_button.visible = false
	for b: Button in [resume_button, save_button, end_button, look_button, _button("Ride again from the start", func(): restart_pressed.emit()), menu_button]:
		b.custom_minimum_size.y = 46
		row.add_child(b)
	col.add_child(row)


## What a ride was like: [[what, how much], …], what was special about it, and a picture.
func show_facts(all: Array, special: Array, seen: Texture2D, seen_text: String) -> void:
	for c in facts.get_children():
		facts.remove_child(c)
		c.queue_free()
	for f: Array in all:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", -2)
		cell.custom_minimum_size.x = 112
		cell.add_child(_label(f[1], 28))
		cell.add_child(_label(f[0], 14, SOFT))
		facts.add_child(cell)
	gold.text = "\n".join(special)
	gold.visible = not special.is_empty()
	picture.texture = seen
	picture_side.visible = seen != null
	picture_text.text = seen_text


# --- content

func show_page(page: String) -> void:
	menu.visible = page == "menu"
	if page != "menu": first_steps.hide()
	ride.visible = page in ["ride", "pause", "finish"]
	if page == "ride":
		awake = 2.0 * AWAKE                      # so they are seen once
	dialog.visible = page in ["pause", "finish"]
	resume_button.visible = page == "pause"
	end_button.visible = page == "pause"
	look_button.visible = page == "finish"
	if page != "finish": save_button.visible = false
	if page == "menu":
		start_button.grab_focus()
	elif page == "pause":
		resume_button.grab_focus()
	elif page == "finish":
		menu_button.grab_focus()


func add_route(path: String, label: String) -> void:
	for i in routes.item_count:
		if routes.get_item_metadata(i) == path:
			routes.select(i)
			return
	routes.add_item(label)
	routes.set_item_metadata(-1, path)
	routes.select(routes.item_count - 1)


func drop_route(path: String) -> void:
	for i in range(routes.item_count - 1, -1, -1): if routes.get_item_metadata(i) == path: routes.remove_item(i)


## Everything in the list of routes: [[path, name], …].
func all_routes() -> Array:
	var out := []
	for i in routes.item_count: out.append([routes.get_item_metadata(i), routes.get_item_text(i)])
	return out


func show_route(r: Route) -> void:
	for v: ProfileView in [menu_profile, profile, map]:
		v.show_route(r)
	route_info.text = Lang.t("%.1f km   ·   %d m climbing", [r.length / 1000.0, roundi(r.ascent)])
	if r.warning != "":
		route_info.text += "\n" + Lang.t(r.warning)


## Switches the display between a route and free roam.
func set_roam(r: Roam) -> void:
	menu_profile.visible = r == null
	start_at.visible = r != null
	real.visible = r == null
	map.visible = r == null
	streets.visible = r != null
	ride_plan.visible = r == null
	roam_keys.visible = r != null
	turns_box.visible = false
	turns.set_meta("shown", "")
	profile.visible = r == null
	streets.show_roam(r)


static var _sign: ImageTexture

## The blue sign for a street that only leads back.
static func _dead_end_sign() -> ImageTexture:
	if _sign == null:
		const BIG := 80                # drawn larger, for smooth edges
		var m := Image.create(BIG, BIG, false, Image.FORMAT_RGBA8)
		m.fill(Color.WHITE)
		m.fill_rect(Rect2i(4, 4, 72, 72), Color("0a5fae"))
		m.fill_rect(Rect2i(34, 30, 13, 46), Color.WHITE)
		m.fill_rect(Rect2i(19, 18, 43, 18), Color.WHITE)
		m.fill_rect(Rect2i(22, 21, 37, 12), Color("e3202a"))
		for x in BIG:                  # round corners
			for y in BIG:
				var p := Vector2(x, y) + Vector2.ONE * 0.5
				if p.distance_to(p.clamp(Vector2.ONE * 11.0, Vector2.ONE * (BIG - 11.0))) > 11.0:
					m.set_pixel(x, y, Color.TRANSPARENT)
		m.resize(20, 20, Image.INTERPOLATE_LANCZOS)
		_sign = ImageTexture.create_from_image(m)
	return _sign


## The next junction: its streets from left to right, the chosen one lit. {} hides it.
func set_turns(j: Dictionary, far: float) -> void:
	turns_box.visible = not j.is_empty()
	if j.is_empty():
		return
	var way: Dictionary = j.options[j.pick]
	turns_info.text = "%s   %d m" % [way.name if way.name != "" else Lang.t("path" if way.small else "street"), roundi(far / 10.0) * 10] + ("   " + Lang.t("dead end") if way.dead_end else "")
	var key := "%s %d" % [j.arc, j.pick]
	if turns.get_meta("shown", "") == key:
		return
	turns.set_meta("shown", key)
	for c in turns.get_children():
		turns.remove_child(c)
		c.queue_free()
	for i in j.options.size():
		var o: Dictionary = j.options[i]
		var arrow: String = "↰" if o.angle < -115.0 else "←" if o.angle < -60.0 else "↖" if o.angle < -22.0 else "↑" if o.angle < 22.0 else "↗" if o.angle < 60.0 else "→" if o.angle < 115.0 else "↱"
		var text: String = o.name if o.name != "" else "path" if o.small else "street"
		var chosen: bool = i == j.pick
		var b := _button(arrow, func(): steered.emit(i - j.pick))
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		b.custom_minimum_size.x = 30
		b.tooltip_text = text
		if o.dead_end:
			b.icon = _dead_end_sign()
			b.tooltip_text = Lang.t(text) + ", " + Lang.t("dead end")
			b.add_theme_constant_override("h_separation", 3)
		for state in ["normal", "hover", "pressed"]:
			var style := _box(Color("178254") if chosen else Color("2a3170"))
			if state != "normal":
				style.bg_color = style.bg_color.lightened(0.15)
			style.set_content_margin_all(2)
			b.add_theme_stylebox_override(state, style)
		turns.add_child(b)


## The lengths of a tour; none for other routes.
func show_lengths(all: Array, now: int) -> void:
	lengths.clear()
	for km: int in all: lengths.add_item(Lang.t("%d km", km), km)
	if not all.is_empty(): lengths.select(all.find(now))
	length_box.visible = not all.is_empty()
	real.visible = all.is_empty() and not start_at.visible      # tours and free roam lie in the city map in any case


func show_error(text: String) -> void:
	route_info.text = text


func set_tile(key: String, text: String, underline := RED) -> void:
	tiles[key][0].text = text
	if key not in zone_bars:
		tiles[key][1].border_color = underline
		return
	var active: int = zones[key].bsearch(text.to_int(), false) if text.is_valid_int() else -1
	var parts: Dictionary = zone_bars[key]
	if parts.active == active:
		return
	parts.active = active
	parts.unit.text = parts.caption + ("  Z%d" % (active + 1) if active >= 0 else "")
	tiles[key][0].add_theme_color_override("font_color", ZONE_COLORS[active] if active >= 0 else Color.WHITE)
	for i in ZONE_COLORS.size():
		parts.bar.get_child(i).color = ZONE_COLORS[i] if active == i else Color("52587c")


## Where the rider is: [district, town, street], any of them may be empty.
func set_place(where: Array) -> void:
	var parts := [where[2], where[0], where[1]].filter(func(t): return t != "")
	place.text = "  ·  ".join(parts)
	place_box.visible = not parts.is_empty()
	place_box.reset_size()


func set_cue(text: String) -> void:
	cue_box.visible = text != ""
	cue.text = text


static func select(button: OptionButton, value: String) -> void:
	for i in button.item_count:
		if button.get_item_metadata(i) == value:
			button.select(i)


## A short time or difference: "8.4 s" or "2:31".
static func gap(seconds: float) -> String:
	return Lang.t("%.1f s", seconds) if seconds < 59.95 else clock(seconds)


## A length of time in whole minutes: "48 min" or "1 h 25 min".
static func hours(seconds: float) -> String:
	var m := maxi(roundi(seconds / 60.0), 1)
	return Lang.t("%d min", m) if m < 60 else Lang.t("%d h %02d min", [m / 60, m % 60])


static func clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]

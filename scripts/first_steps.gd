class_name FirstSteps extends ColorRect
## Three questions at the first start: language, weight and power, sensors. Every one has an answer already, so it can be left at any time.

signal closed
signal language_picked(id: String)
signal sensors_wanted

const STEPS := 3
# watts for each kilogram: what people hold for an hour
const HABITS := [["Now and then", 1.8], ["Every week", 2.5], ["A lot", 3.3]]

var weight := SpinBox.new()
var ftp := SpinBox.new()
var step := 0
var _pages: Array[Control] = []
var _count: Label
var _back: Button
var _next: Button
var _skip: Button
var _tongues := {}
var _habits: Array[Button] = []
var _found: Label
var _by_hand := false                # the rider has typed the FTP


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.05, 0.05, 0.15, 0.6)
	visible = false
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var style := UI._box(Color("171c44"), 0.0, UI.RED)
	style.set_content_margin_all(34)
	var panel := UI._panel(style)
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(600, 400)
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	_count = UI._label("", 16, UI.SOFT)
	col.add_child(_count)
	for make: Callable in [_welcome, _about_you, _your_bike]:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 14)
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		make.call(page)
		col.add_child(page)
		_pages.append(page)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_skip = _button("Skip", close)
	_back = _button("Back", func() -> void: show_step(step - 1))
	_next = _button("Next", next)
	_next.add_theme_font_size_override("font_size", 22)
	_next.add_theme_stylebox_override("normal", UI._box(UI.RED, 0.12))
	_next.add_theme_stylebox_override("hover", UI._box(Color("ff6474"), 0.12))
	_next.custom_minimum_size.x = 170
	row.add_child(_skip)
	row.add_spacer(false)
	row.add_child(_back)
	row.add_child(_next)
	col.add_child(row)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	return b


func _text(col: Control, text: String, size := 18, color := Color.WHITE) -> Label:
	var l := UI._label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	return l


func _welcome(col: VBoxContainer) -> void:
	_text(col, "Welcome to Rheinwatt", 32)
	_text(col, "Ride your spin bike or trainer through Düsseldorf, Meerbusch and Ratingen. Three short questions, then you can start.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for id: String in Lang.ALL:
		var b := _button(Lang.ALL[id], func() -> void: language_picked.emit(id))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(190, 58)
		b.add_theme_font_size_override("font_size", 22)
		row.add_child(b)
		_tongues[id] = b
	col.add_child(row)


func _about_you(col: VBoxContainer) -> void:
	_text(col, "About you", 32)
	_text(col, "Your weight decides how fast you climb. From how often you ride follows a first guess of your power; you can change it at any time.")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	weight.min_value = 30
	weight.max_value = 200
	weight.value = 75
	weight.suffix = "kg"
	weight.value_changed.connect(func(_v: float) -> void: _guess())
	grid.add_child(UI._label("Weight", 18))
	grid.add_child(UI.stepper(weight, 1.0))
	grid.add_child(UI._label("I ride a bike", 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var one := ButtonGroup.new()
	for h: Array in HABITS:
		var b := _button(h[0], func() -> void:
			_by_hand = false
			_guess())
		b.toggle_mode = true
		b.button_group = one
		b.custom_minimum_size.x = 128
		row.add_child(b)
		_habits.append(b)
	grid.add_child(row)
	ftp.min_value = 30
	ftp.max_value = 600
	ftp.value = 200
	ftp.suffix = "W"
	ftp.value_changed.connect(func(_v: float) -> void: _by_hand = true)
	grid.add_child(UI._label("FTP", 18))
	grid.add_child(UI.stepper(ftp, 5.0))
	col.add_child(grid)
	_text(col, "FTP is the power you can hold for about an hour. If you do not know it, leave the guess; the workout “FTP test, ramp” measures it later.", 16, UI.SOFT)


func _your_bike(col: VBoxContainer) -> void:
	_text(col, "Your bike", 32)
	_text(col, "Power, cadence and pulse come from your bike, a power meter or a chest strap, with Bluetooth or ANT+. Pedal a few turns so that they wake up.")
	var find := _button("Look for sensors", func() -> void: sensors_wanted.emit())
	find.custom_minimum_size = Vector2(260, 50)
	find.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(find)
	_found = _text(col, "", 18, Color("56e6a3"))
	_text(col, "Without sensors you can ride with simulated power: the arrow keys up and down change it. On a bike with a lever or a knob you set the resistance yourself; the game only says when.", 16, UI.SOFT)


## The first guess, or later the values that are there.
func open(kilos := 75.0, watts := 0.0) -> void:
	weight.set_value_no_signal(kilos)
	if watts > 0.0:
		ftp.set_value_no_signal(watts)
		_by_hand = true
		for b in _habits: b.set_pressed_no_signal(false)
	else:
		_by_hand = false
		_habits[1].set_pressed_no_signal(true)
		_guess()
	show()
	show_step(0)


func _guess() -> void:
	if _by_hand: return
	for i in _habits.size():
		if _habits[i].button_pressed: ftp.set_value_no_signal(roundf(weight.value * float(HABITS[i][1]) / 5.0) * 5.0)


## What is connected so far, for the last page.
func tell(sensors: Sensors) -> void:
	var names := PackedStringArray()
	for d: Dictionary in sensors.devices.values(): names.append(str(d.label))
	_found.text = Lang.t("Chosen: %s", ", ".join(names)) if not names.is_empty() else ""
	_found.visible = not names.is_empty()


func show_step(i: int) -> void:
	step = clampi(i, 0, STEPS - 1)
	for k in _pages.size(): _pages[k].visible = k == step
	_count.text = Lang.t("Step %d of %d", [step + 1, STEPS])
	_back.visible = step > 0
	_next.text = "Next" if step < STEPS - 1 else "Done"
	for id: String in _tongues: _tongues[id].set_pressed_no_signal(id == Lang.current())
	if visible: _next.grab_focus()


func next() -> void:
	if step < STEPS - 1: show_step(step + 1)
	else: close()


func close() -> void:
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

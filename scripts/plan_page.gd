extends Control
## The weekly plan: what for, how many hours, which days, and the next four weeks.
signal closed
signal changed

const SOFT := Color("b9c4ff")
const HEAD := Color("8fd0ff")
const MARKS := {"done": ["done", Color("56e6a3")], "partly": ["partly", Color("ffdb65")], "missed": ["missed", Color("ff8995")], "open": ["", Color.WHITE]}

var plan: Plan
var book: Logbook
var today := 0
var goals := OptionButton.new()
var hours := SpinBox.new()
var days: Array[Button] = []
var switch := Button.new()
var why := UI._label("", 16, SOFT)
var grid := GridContainer.new()
var done := Button.new()
var _filling := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var style := UI._box(Color("1a1c45"))
	style.set_content_margin_all(36)
	var panel := UI._panel(style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	panel.add_child(col)
	var line := HBoxContainer.new()
	var head := UI._label("WEEKLY PLAN", 36)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(head)
	switch.pressed.connect(_switch)
	line.add_child(switch)
	done.text = "Close  (Esc)"
	done.pressed.connect(close)
	line.add_child(done)
	col.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UI._label("I want to", 17))
	for id: String in Plan.GOALS:
		goals.add_item(Plan.GOALS[id][0])
		goals.set_item_metadata(-1, id)
	goals.item_selected.connect(func(_i: int) -> void: _take())
	row.add_child(goals)
	row.add_child(UI._label("with", 17))
	hours.min_value = 1.0
	hours.max_value = 12.0
	hours.step = 0.5
	hours.custom_minimum_size.x = 150
	hours.value_changed.connect(func(_v: float) -> void: _take())
	row.add_child(hours)
	row.add_child(UI._label("on", 17))
	for i in 7:
		var b := Button.new()
		b.text = Lang.t(Plan.DAYS[i]).left(2)
		b.tooltip_text = Plan.DAYS[i]
		b.toggle_mode = true
		b.custom_minimum_size.x = 44
		var lit := UI._box(Color("178254"), 0.12)
		b.add_theme_stylebox_override("pressed", lit)
		b.add_theme_stylebox_override("hover_pressed", lit)
		b.toggled.connect(func(_on: bool) -> void: _take())
		days.append(b)
		row.add_child(b)
	col.add_child(row)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(why)
	grid.columns = 8
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)


func open(the_plan: Plan, the_book: Logbook) -> void:
	plan = the_plan
	book = the_book
	today = Logbook.day_of(int(Time.get_unix_time_from_system()))
	_filling = true
	UI.select(goals, plan.goal)
	hours.value = plan.hours
	for i in 7: days[i].set_pressed_no_signal(plan.days.has(i))
	_filling = false
	refresh()
	show()
	done.grab_focus()


func _take() -> void:
	if _filling: return
	plan.goal = goals.get_selected_metadata()
	plan.hours = hours.value
	plan.days = range(7).filter(func(i: int) -> bool: return days[i].button_pressed)
	if plan.on: plan.save()
	refresh()
	changed.emit()


func _switch() -> void:
	if plan.on:
		plan.on = false
		plan.save()
	else:
		plan.start = 0
		plan.begin(today)
	refresh()
	changed.emit()


func refresh() -> void:
	hours.suffix = Lang.t("h a week")
	switch.text = "Stop the plan" if plan.on else "Start this plan"
	switch.disabled = plan.days.is_empty()
	var first := maxi(plan.number_of(today), 0) if plan.on else 0
	if not plan.on: plan.begun = today
	if not plan.on: plan.start = Plan.monday(today)              # a look at what it would be
	var sum := 0
	for o: Dictionary in plan.week(first): sum += o.minutes
	why.text = "Choose at least one day." if plan.days.is_empty() else Lang.t("%s: %s. Three weeks grow, the fourth is easy, and every eight weeks a test shows what it has brought.%s", [Plan.GOALS[plan.goal][0], Plan.GOALS[plan.goal][2], "" if absf(sum / 60.0 - plan.hours) < 1.0 else Lang.t("  With these days it comes to about %.1f h a week.", (sum / 60.0))])
	for c in grid.get_children(): c.free()
	grid.add_child(UI._label("", 14))
	for d: String in Plan.DAYS:
		var l := UI._label(d, 14, HEAD)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
	for w in range(first, first + 4):
		var week := plan.week(w)
		var minutes := 0
		for o: Dictionary in week: minutes += o.minutes
		grid.add_child(UI._label(Lang.t("Week %d", w + 1) + ("\n" + Lang.t("easy") if w % 4 == 3 else "") + Lang.t("\n%.1f h", minutes / 60.0), 15, SOFT))
		for d in 7:
			var day := plan.start + w * 7 + d
			var here := week.filter(func(o: Dictionary) -> bool: return o.day == day)
			var box := UI._box(Color("232a66") if not here.is_empty() else Color("1e2152"), 0.0)
			box.set_content_margin_all(8)
			if day == today:
				box.border_color = Color("ffd76a")
				box.set_border_width_all(2)
			var cell := UI._panel(box)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 1)
			cell.add_child(col)
			var date := Time.get_date_dict_from_unix_time(day * 86400)
			col.add_child(UI._label("%d.%d." % [date.day, date.month], 12, Color(SOFT, 0.8)))
			if not here.is_empty():
				var o: Dictionary = here[0]
				var name := UI._label(Workout.name_of(o.workout), 15, Color("ffb27a") if Plan.is_hard(o.workout) else Color.WHITE)
				name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				col.add_child(name)
				col.add_child(UI._label(Lang.t("%d min", o.minutes), 13, SOFT))
				var mark: Array = MARKS[Plan.state(o, book, today)] if plan.on and day >= plan.begun else MARKS.open
				if mark[0] != "": col.add_child(UI._label(mark[0], 13, mark[1]))
				cell.tooltip_text = Workout.LIST[o.workout][1]
			grid.add_child(cell)
	if not plan.on: plan.start = 0


func close() -> void:
	hide()
	closed.emit()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

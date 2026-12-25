extends Control
## The training plan: what for, how long, how many hours, which days; all its weeks as a chart, three of them day by day, and why it is
## made like this.
signal closed
signal changed

const SOFT := Color("b9c4ff")
const HEAD := Color("8fd0ff")
const HARD := Color("ffb27a")
const MARKS := {"done": ["done", Color("56e6a3")], "partly": ["partly", Color("ffdb65")], "missed": ["missed", Color("ff8995")], "open": ["", Color.WHITE]}
const SHOWN := 3                     # weeks day by day

var plan: Plan
var book: Logbook
var ftp := 0.0
var today := 0
var first := 0                       # the first week that is shown
var goals := OptionButton.new()
var kilometres := SpinBox.new()
var hours := SpinBox.new()
var spans := OptionButton.new()
var feels := OptionButton.new()
var lift := CheckButton.new()
var days: Array[Button] = []
var switch := Button.new()
var why := UI._label("", 16, SOFT)
var chart := Chart.new()
var grid := GridContainer.new()
var done := Button.new()
var science := AcceptDialog.new()
var _filling := false


## All weeks of the plan: how much is asked, and how much was done.
class Chart extends Control:
	signal picked(week: int)
	var weeks := []                  # {asked, done, phase, easy, test, goal}, minutes
	var here := -1                   # the week that is running
	var shown := 0
	var over := -1

	func _gui_input(e: InputEvent) -> void:
		if weeks.is_empty() or e is not InputEventMouse: return
		var at := clampi(int(e.position.x / size.x * weeks.size()), 0, weeks.size() - 1)
		if at != over:
			over = at
			queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: picked.emit(at)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			over = -1
			queue_redraw()

	func _draw() -> void:
		if weeks.is_empty(): return
		var font := get_theme_default_font()
		var most := 60.0
		for w: Dictionary in weeks: most = maxf(most, maxf(w.asked, w.done))
		var wide := size.x / weeks.size()
		var floor_y := size.y - 20.0
		var high := (floor_y - 20.0) / most
		draw_rect(Rect2(shown * wide, 0, minf(SHOWN * wide, size.x - shown * wide), floor_y), Color(1, 1, 1, 0.05))
		draw_line(Vector2(0, floor_y), Vector2(size.x, floor_y), Color(1, 1, 1, 0.25), 1.0)
		var began := 0
		for i in weeks.size():
			var w: Dictionary = weeks[i]
			var bar := Rect2(i * wide + wide * 0.2, floor_y - w.asked * high, wide * 0.6, w.asked * high)
			_bar(bar, Color("46509e") if i != over else Color("5c67bd"))
			if w.done > 0.0: _bar(Rect2(bar.position.x + bar.size.x * 0.22, floor_y - w.done * high, bar.size.x * 0.56, w.done * high), Color("56e6a3"))
			if i == here: draw_rect(Rect2(i * wide + wide * 0.2 - 3, floor_y - w.asked * high - 3, wide * 0.6 + 6, w.asked * high + 6), Color("ffd76a"), false, 2.0)
			var text: String = Lang.t("goal") if w.goal else Lang.t("test") if w.test else Lang.num(w.asked / 60.0, 1) + " h" if i == over or i == here or weeks.size() <= 12 else ""
			if text != "": draw_string(font, Vector2(i * wide - 12, minf(bar.position.y, floor_y - w.done * high) - 6), text, HORIZONTAL_ALIGNMENT_CENTER, wide + 24, 14, Color.WHITE if i == here or i == over else SOFT)
			if i == weeks.size() - 1 or weeks[i + 1].phase != w.phase:
				draw_string(font, Vector2(began * wide, size.y - 4), Lang.t(Plan.PHASES[w.phase]), HORIZONTAL_ALIGNMENT_CENTER, (i + 1 - began) * wide, 14, HEAD)
				if i < weeks.size() - 1: draw_line(Vector2((i + 1) * wide, floor_y), Vector2((i + 1) * wide, size.y), Color(1, 1, 1, 0.3), 1.0)
				began = i + 1

	func _bar(r: Rect2, colour: Color) -> void:
		var b := StyleBoxFlat.new()
		b.bg_color = colour
		b.corner_radius_top_left = 4
		b.corner_radius_top_right = 4
		draw_style_box(b, r)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var style := UI._box(Color("1a1c45"))
	style.set_content_margin_all(28)
	var panel := UI._panel(style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var line := HBoxContainer.new()
	var head := UI._label("TRAINING PLAN", 32)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(head)
	var ask := Button.new()
	ask.text = "Why like this?"
	ask.pressed.connect(func() -> void: science.popup_centered(Vector2i(980, 620)))
	line.add_child(ask)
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
	_number(row, kilometres, 30, 300, 5, "km")
	for n: int in Plan.SPANS:
		spans.add_item("without an end")
		spans.set_item_metadata(-1, n)
	spans.item_selected.connect(func(_i: int) -> void: _take())
	row.add_child(spans)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	row.add_child(UI._label("Today I feel", 17))
	for id: String in Plan.FEELINGS:
		feels.add_item(Plan.FEELINGS[id])
		feels.set_item_metadata(-1, id)
	feels.tooltip_text = "Tired or ill changes what is suggested for today. What was hard moves to a later day."
	feels.item_selected.connect(func(i: int) -> void:
		plan.feel = [feels.get_item_metadata(i), today]
		plan.save()
		refresh()
		changed.emit())
	row.add_child(feels)
	col.add_child(row)
	var second := HBoxContainer.new()
	second.add_theme_constant_override("separation", 12)
	_number(second, hours, 1.0, 14.0, 0.5, "")
	second.add_child(UI._label("on", 17))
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
		second.add_child(b)
	lift.text = "Strength training too"
	lift.tooltip_text = Plan.STRENGTH
	lift.add_theme_constant_override("h_separation", 14)
	lift.toggled.connect(func(_on: bool) -> void: _take())
	second.add_child(lift)
	col.add_child(second)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(why)
	chart.custom_minimum_size.y = 132
	chart.picked.connect(func(w: int) -> void:
		first = w
		refresh())
	col.add_child(chart)
	grid.columns = 8
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	_build_science()


func _number(row: Control, box: SpinBox, low: float, high: float, step: float, unit: String) -> void:
	box.min_value = low
	box.max_value = high
	box.step = step
	box.suffix = unit
	box.custom_minimum_size.x = 190 if unit == "" else 120
	box.value_changed.connect(func(_v: float) -> void: _take())
	if step < 1.0: UI.halves(box)
	row.add_child(box)


func _build_science() -> void:
	science.title = "Why like this?"
	science.ok_button_text = "Close"
	science.add_theme_stylebox_override("panel", UI._box(Color("171c44")))
	add_child(science)
	var roll := ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	science.add_child(roll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	roll.add_child(col)
	for s: Array in Plan.SCIENCE:
		for x: Array in [[s[0], 19, Color.WHITE], [s[1], 16, SOFT], [s[2], 14, Color("ffd76a")], [s[3], 13, HEAD]]:
			if x[0] == "": continue
			var l := UI._label(x[0], x[1], x[2])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size.y = 12
		col.add_child(gap)
	var last := UI._label("The studies speak of groups; you are one person. This is general advice and no medical one. If you have a heart condition, chest pain or have not trained for a long time, see a doctor first.", 15, SOFT)
	last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(last)


func open(the_plan: Plan, the_book: Logbook, the_ftp := 0.0) -> void:
	plan = the_plan
	book = the_book
	ftp = the_ftp
	today = Logbook.day_of(int(Time.get_unix_time_from_system()))
	first = maxi(plan.number_of(today), 0) if plan.on else 0
	_filling = true
	UI.select(goals, plan.goal)
	hours.value = plan.hours
	kilometres.value = plan.km
	for i in spans.item_count:
		if spans.get_item_metadata(i) > 0: spans.set_item_text(i, Lang.t("%d weeks", spans.get_item_metadata(i)))
		if spans.get_item_metadata(i) == plan.weeks: spans.select(i)
	for i in 7:
		days[i].text = Lang.t(Plan.DAYS[i]).left(2)          # the language may have changed
		days[i].set_pressed_no_signal(plan.days.has(i))
	lift.set_pressed_no_signal(plan.strength)
	UI.select(feels, plan.feeling(today))
	_filling = false
	refresh()
	show()
	done.grab_focus()


func _take() -> void:
	if _filling: return
	plan.goal = goals.get_selected_metadata()
	plan.hours = hours.value
	plan.km = int(kilometres.value)
	plan.weeks = spans.get_selected_metadata()
	plan.strength = lift.button_pressed
	plan.days = range(7).filter(func(i: int) -> bool: return days[i].button_pressed)
	if plan.on: plan.save()
	refresh()
	changed.emit()


func _switch() -> void:
	if plan.on:
		plan.on = false
		plan.start = 0
		plan.save()
	else:
		plan.start = 0
		plan.begin(today, book, ftp)
	first = 0
	refresh()
	changed.emit()


func refresh() -> void:
	hours.suffix = Lang.t("h a week")
	kilometres.visible = plan.goal == "endurance"
	switch.text = "Stop the plan" if plan.on else "Start this plan"
	switch.disabled = plan.days.is_empty()
	if not plan.on:                                               # a look at what it would be
		plan.begun = today
		plan.start = Plan.monday(today)
		plan.used_to(book, today)
	var now := plan.number_of(today)
	var count := plan.weeks if plan.weeks > 0 else maxi(now, 0) / Plan.CYCLE * Plan.CYCLE + Plan.CYCLE
	first = clampi(first, 0, maxi(count - SHOWN, 0))
	var all := plan.all(count, book, today) if not plan.days.is_empty() else []
	if not all.is_empty(): all[0] = all[0].filter(func(o: Dictionary) -> bool: return o.day >= plan.begun)      # it may begin in the middle of a week
	why.text = "Choose at least one day." if all.is_empty() else _words(all, now)
	chart.weeks = []
	for n in all.size():
		var p := plan.part(n)
		var w := {asked = 0.0, done = 0.0, phase = p.phase, easy = p.easy, test = false, goal = false}
		for o: Dictionary in all[n]:
			w.asked += o.minutes
			if o.has("goal"): w.goal = true
			elif o.workout == "ramp": w.test = true
		if plan.on:
			for r: Dictionary in book.rides:
				var d := Logbook.day_of(r.when)
				if d >= plan.begun and plan.number_of(d) == n: w.done += r.seconds / 60.0
		chart.weeks.append(w)
	chart.here = now if plan.on else -1
	chart.shown = first
	chart.queue_redraw()
	for c in grid.get_children(): c.free()
	grid.add_child(UI._label("", 13))
	for d: String in Plan.DAYS:
		var l := UI._label(d, 14, HEAD)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
	for n in range(first, mini(first + SHOWN, all.size())): _show_week(n, all[n])
	if not plan.on: plan.start = 0


func _show_week(n: int, week: Array) -> void:
	var p := plan.part(n)
	var minutes := 0
	for o: Dictionary in week: minutes += o.minutes
	grid.add_child(UI._label(Lang.t("Week %d", n + 1) + "\n" + Lang.t("easy" if p.easy else Plan.PHASES[p.phase]) + Lang.t("\n%.1f h", minutes / 60.0), 14, SOFT))
	for d in 7:
		var day := plan.start + n * 7 + d
		var here := week.filter(func(o: Dictionary) -> bool: return o.day == day)
		var box := UI._box(Color("232a66") if not here.is_empty() else Color("1e2152"), 0.0)
		box.set_content_margin_all(7)
		if day == today or not here.is_empty() and here[0].has("goal"):
			box.border_color = Color("ffd76a") if day == today else Color("ff4d5e")
			box.set_border_width_all(2)
		var cell := UI._panel(box)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size.x = 132
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		cell.add_child(col)
		var date := Time.get_date_dict_from_unix_time(day * 86400)
		var top := UI._label("%d.%d." % [date.day, date.month], 13, Color(SOFT, 0.9))
		col.add_child(top)
		if not here.is_empty():
			var o: Dictionary = here[0]
			top.text += "   " + Lang.t("%d min", o.minutes)
			var name := UI._label(Lang.t(Workout.name_of(o.workout)).replace(" × ", "\u00a0×\u00a0") if not o.has("goal") or plan.goal != "endurance" else Lang.t("%d km!", plan.km), 14, HARD if Plan.is_hard(o.workout) else Color.WHITE)
			name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(name)
			var mark: Array = MARKS[Plan.state(o, book, today)] if plan.on and day >= plan.begun else MARKS.open
			var notes := []
			if o.has("given_up") and mark[0] != "done": mark = [Lang.t("moved to %s", Plan.day_name(o.given_up)) if o.given_up > 0 else "let go", SOFT]
			if mark[0] != "": notes.append([mark[0], mark[1]])
			if o.has("moved"): notes.append([Lang.t("from %s", Plan.day_name(o.moved)), SOFT])
			if o.has("strength"): notes.append(["+ strength", MARKS.done[1] if Plan.lifted(day, book) else Color("d9b8ff")])
			for x: Array in notes: col.add_child(UI._label(x[0], 13, x[1]))
			cell.tooltip_text = Lang.t(Workout.entry(o.workout)[0]) + "\n" + Lang.t(Workout.entry(o.workout)[1]) + ("\n\n" + Lang.t(Plan.STRENGTH) if o.has("strength") else "")
		grid.add_child(cell)


## In words: what it does, how it is going, and whether the goal is within reach.
func _words(all: Array, now: int) -> String:
	var out := Lang.t(Plan.GOALS[plan.goal][2]) + "."
	if plan.weeks > 0:
		var date := Time.get_date_dict_from_unix_time(plan.goal_day() * 86400)
		out += " " + Lang.t("The goal is on %s, %d.%d.", [Plan.day_name(plan.goal_day()), date.day, date.month])
	var most := 0
	var longest := 0
	for n in all.size():
		var sum := 0
		for o: Dictionary in all[n]:
			sum += o.minutes
			if not o.has("goal"): longest = maxi(longest, o.minutes)
		if not all[n].any(func(o: Dictionary) -> bool: return o.has("goal")): most = maxi(most, sum)
	if most < plan.hours * 60.0 * 0.8 or most > plan.hours * 60.0 * 1.25: out += Lang.t(" With these days it comes to at most %.1f h a week.", most / 60.0)
	if plan.goal == "endurance" and plan.weeks > 0:
		var time := plan.ride_time(book)
		out += Lang.t(" %d km take you about %.1f h; the longest ride before that is %.1f h.", [plan.km, time / 60.0, longest / 60.0])
		if longest < time * 0.6: out += Lang.t(" That is a big step: more hours, more weeks or fewer kilometres would make it safer.")
	if plan.on and now >= 0:
		var score := plan.score(book, today)
		if score[1] > 0: out += Lang.t(" So far %d of %d training days.", score)
		if plan.ftp_then > 0.0 and absf(ftp - plan.ftp_then) >= 1.0: out += Lang.t(" FTP %d W at the start, %d W now.", [roundi(plan.ftp_then), roundi(ftp)])
	return out


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

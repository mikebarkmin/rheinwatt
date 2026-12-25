extends Control
## How the training goes: what to do today, the last twelve weeks, and the best efforts. Reads Logbook.
signal picked(workout: String)
signal take_old
signal sync_wanted
signal plan_wanted
signal rides_wanted
signal closed

const WEEKS := 12
const BAR := Color("3987e5")
const OTHER := Color("d95926")
const SOFT := Color("b9c4ff")
const SHOWN := {"load": ["Training load", ""], "seconds": ["Hours", " h"], "metres": ["Kilometres", " km"]}

var book: Logbook
var weight := 75.0
var today := 0
var head := UI._label("", 28)
var tip_title := UI._label("", 24)
var tip_text := UI._label("", 16, SOFT)
var tip_button := Button.new()
var state_text := UI._label("", 16)
var totals := UI._label("", 16, SOFT)
var what := OptionButton.new()
var bars := Bars.new()
var table := GridContainer.new()
var legend := HBoxContainer.new()
var polar: Polar
var plan: Plan
var flow := Button.new()
var flow_box := AcceptDialog.new()
var flow_id := LineEdit.new()
var flow_secret := LineEdit.new()
var flow_status := UI._label("", 16)
var flow_connect := Button.new()
var flow_forget := Button.new()
var old := Button.new()
var done := Button.new()
var _tip := ""


## One bar a week; the one under the mouse says its number.
class Bars extends Control:
	var weeks := []
	var kind := "load"
	var over := -1
	const LEFT := 36.0

	func _init() -> void:
		custom_minimum_size = Vector2(420, 230)
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_EXPAND_FILL
		mouse_exited.connect(func() -> void:
			over = -1
			queue_redraw())

	func other(w: Dictionary) -> float:
		return w.get(kind + "_other", 0.0) / {"load": 1.0, "seconds": 3600.0, "metres": 1000.0}[kind]

	func amount(w: Dictionary) -> float:
		return other(w) + w[kind] / {"load": 1.0, "seconds": 3600.0, "metres": 1000.0}[kind]

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion and not weeks.is_empty():
			over = clampi(int((e.position.x - LEFT) / (size.x - LEFT) * weeks.size()), 0, weeks.size() - 1)
			queue_redraw()

	func _draw() -> void:
		var font := get_theme_default_font()
		var top := 0.0
		for w: Dictionary in weeks: top = maxf(top, amount(w))
		if top <= 0.0:
			draw_string(font, Vector2(0, size.y / 2.0), Lang.t("No rides with measured power in these weeks yet." if kind == "load" else "No rides in these weeks yet."), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, SOFT)
			return
		var step := pow(10.0, floorf(log(top) / log(10.0)))
		step = step if top / step >= 4.0 else step / 2.0 if top / step >= 2.0 else step / 4.0
		var floor_y := size.y - 22.0
		var high := (floor_y - 26.0) / top
		var at := step
		while at <= top:
			var y := floor_y - at * high
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.10), 1.0)
			draw_string(font, Vector2(0, y - 3.0), Lang.num(at, 1 if step < 1.0 else 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(SOFT, 0.85))
			at += step
		draw_line(Vector2(0, floor_y), Vector2(size.x, floor_y), Color(1, 1, 1, 0.25), 1.0)
		var wide := (size.x - LEFT) / weeks.size()
		draw_set_transform(Vector2(LEFT, 0))
		for i in weeks.size():
			var v := amount(weeks[i])
			var bar := Rect2(i * wide + wide * 0.22, floor_y - v * high, wide * 0.56, v * high)
			if v > 0.0:
				var more := other(weeks[i]) * high
				for part: Array in [[Rect2(bar.position + Vector2(0, more), bar.size - Vector2(0, more)), BAR, more <= 0.0], [Rect2(bar.position, Vector2(bar.size.x, more - 2.0 if more < bar.size.y else more)), OTHER, true]]:
					if part[0].size.y <= 0.0: continue
					var b := StyleBoxFlat.new()
					b.bg_color = (part[1] as Color).lightened(0.25) if i == over else part[1]
					if part[2]:
						b.corner_radius_top_left = 4
						b.corner_radius_top_right = 4
					draw_style_box(b, part[0])
			var date := Time.get_date_dict_from_unix_time(int(weeks[i].start) * 86400)
			if i == weeks.size() - 1: draw_string(font, Vector2((i + 1) * wide - 140.0, size.y - 5.0), Lang.t("this week"), HORIZONTAL_ALIGNMENT_RIGHT, 140.0, 14, SOFT)
			elif i % 2 == (weeks.size() - 1) % 2: draw_string(font, Vector2(i * wide - 10.0, size.y - 5.0), "%d.%d." % [date.day, date.month], HORIZONTAL_ALIGNMENT_CENTER, wide + 20.0, 14, SOFT)
			if i == over or over < 0 and i == weeks.size() - 1 and v > 0.0:
				draw_string(font, Vector2(i * wide - 30.0, bar.position.y - 6.0), Lang.num(v, 0 if v >= 10.0 or kind == "load" else 1) + SHOWN[kind][1], HORIZONTAL_ALIGNMENT_CENTER, wide + 60.0, 15, Color.WHITE)
		draw_set_transform(Vector2.ZERO)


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
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.clip_text = true
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(head)
	old.pressed.connect(func() -> void: take_old.emit())
	line.add_child(old)
	for x: Array in [["All rides", rides_wanted], ["Weekly plan", plan_wanted]]:
		var b := Button.new()
		b.text = x[0]
		b.pressed.connect(func() -> void: (x[1] as Signal).emit())
		line.add_child(b)
	flow.text = "Polar Flow"
	flow.tooltip_text = "Counts your other workouts too, and how well you slept"
	flow.pressed.connect(func() -> void: _show_flow())
	line.add_child(flow)
	done.text = "Close  (Esc)"
	done.pressed.connect(close)
	line.add_child(done)
	col.add_child(line)
	var tip := UI._box(Color("232a66"))
	tip.set_content_margin_all(18)
	var card := UI._panel(tip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UI._label("TODAY", 14, Color("8fd0ff")))
	words.add_child(tip_title)
	tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(tip_text)
	row.add_child(words)
	tip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tip_button.add_theme_stylebox_override("normal", UI._box(UI.RED, 0.12))
	tip_button.add_theme_stylebox_override("hover", UI._box(Color("ff6474"), 0.12))
	tip_button.pressed.connect(func() -> void:
		picked.emit(_tip)
		close())
	row.add_child(tip_button)
	card.add_child(row)
	col.add_child(card)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 48)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(both)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.4
	var top := HBoxContainer.new()
	var name := UI._label("THE LAST TWELVE WEEKS", 14, Color("8fd0ff"))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	for id: String in SHOWN:
		what.add_item(SHOWN[id][0])
		what.set_item_metadata(-1, id)
	what.item_selected.connect(func(i: int) -> void:
		bars.kind = what.get_item_metadata(i)
		bars.queue_redraw())
	top.add_child(what)
	left.add_child(top)
	left.add_child(bars)
	for x: Array in [["Cycling", BAR], ["Other sports", OTHER]]:
		var dot := ColorRect.new()
		dot.color = x[1]
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		legend.add_child(dot)
		legend.add_child(UI._label(x[0], 14, SOFT))
	legend.add_theme_constant_override("separation", 8)
	left.add_child(legend)
	left.add_child(totals)
	both.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	right.add_child(UI._label("BEST POWER", 14, Color("8fd0ff")))
	table.columns = 4
	table.add_theme_constant_override("h_separation", 26)
	table.add_theme_constant_override("v_separation", 8)
	right.add_child(table)
	right.add_child(UI._label("FORM", 14, Color("8fd0ff")))
	state_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state_text.mouse_filter = Control.MOUSE_FILTER_PASS
	state_text.tooltip_text = "Load 100 is one hour at your FTP. The load of other sports is estimated from the pulse; the first value of your heart rate zone 5 counts as the threshold.\nFitness is the mean load a day over about six weeks, tiredness over about one week."
	right.add_child(state_text)
	both.add_child(right)
	_build_flow()


func _build_flow() -> void:
	flow_box.title = "Polar Flow"
	flow_box.ok_button_text = "Close"
	flow_box.add_theme_stylebox_override("panel", UI._box(Color("171c44")))
	add_child(flow_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	flow_box.add_child(col)
	var text := UI._label("Your workouts of all sports and your Nightly Recharge then count for\nthe training load and today's suggestion. The game only reads them, and keeps them on\nthis computer. If your watch records a ride in the game as well, it is counted once.", 16)
	col.add_child(text)
	col.add_child(UI._label("1.  Make your own key on Polar's page. Enter this address there as the redirect URL:", 16))
	var line := HBoxContainer.new()
	var address := LineEdit.new()
	address.text = Polar.CALLBACK
	address.editable = false
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(address)
	var copy := Button.new()
	copy.text = "Copy"
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(Polar.CALLBACK))
	line.add_child(copy)
	var site := Button.new()
	site.text = "Open Polar's page"
	site.pressed.connect(func() -> void: OS.shell_open(Polar.ADMIN))
	line.add_child(site)
	col.add_child(line)
	col.add_child(UI._label("2.  Copy the key from there to here, connect, and log in with your browser:", 16))
	flow_id.placeholder_text = "Client ID"
	flow_secret.placeholder_text = "Client secret"
	flow_secret.secret = true
	col.add_child(flow_id)
	col.add_child(flow_secret)
	var last := HBoxContainer.new()
	flow_connect.text = "Connect"
	flow_connect.pressed.connect(func() -> void:
		if polar.connected(): sync_wanted.emit()
		else: polar.connect_to(flow_id.text, flow_secret.text)
		flow_secret.clear())
	last.add_child(flow_connect)
	flow_forget.text = "Disconnect"
	flow_forget.pressed.connect(func() -> void: polar.forget())
	last.add_child(flow_forget)
	col.add_child(last)
	col.add_child(flow_status)


func _show_flow() -> void:
	flow_id.text = polar.client
	flow_news()
	flow_box.popup_centered()


## Polar has something new to say.
func flow_news() -> void:
	flow_status.text = polar.status
	flow_connect.text = "Look for new workouts" if polar.connected() else "Connect"
	flow_forget.visible = polar.connected()
	if visible: refresh(-1)


func open(from: Logbook, kilos: float, older: int) -> void:
	book = from
	weight = kilos
	today = Logbook.day_of(int(Time.get_unix_time_from_system()))
	refresh(older)
	show()
	done.grab_focus()


func refresh(older: int) -> void:
	head.text = Lang.t("PROGRESS") + "  ·  " + Lang.t(book.title if book.title != "" else book.who)
	if older >= 0: old.visible = older > 0
	if older > 0: old.text = Lang.t("Take over one older ride") if older == 1 else Lang.t("Take over %d older rides", older)
	old.tooltip_text = "Rides saved before each rider had a logbook. Take them only if they are yours."
	var tip := book.advice(today, polar.last_night(), plan)
	_tip = tip[0]
	tip_title.text = tip[1]
	tip_text.text = tip[2]
	tip_button.visible = _tip != ""
	tip_button.text = Workout.entry(_tip)[0] if _tip != "" else ""
	bars.weeks = book.weeks(WEEKS, today)
	bars.queue_redraw()
	var now: Dictionary = bars.weeks[-1]
	var before: Dictionary = bars.weeks[-2]
	totals.text = Lang.t("This week  %.1f h   ·   %.0f km   ·   rides  %d%s          last week  %.1f h   ·   %.0f km", [(now.seconds + now.seconds_other) / 3600.0, now.metres / 1000.0, now.rides, Lang.t("   ·   %d other", now.others) if now.others > 0 else "", (before.seconds + before.seconds_other) / 3600.0, before.metres / 1000.0])
	legend.visible = bars.weeks.any(func(w: Dictionary) -> bool: return w.others > 0)
	for n in table.get_children(): n.free()
	for t: String in ["", "ever", "W/kg", "last 6 weeks"]: table.add_child(UI._label(t, 14, SOFT))
	var since := int(Time.get_unix_time_from_system()) - 42 * 86400
	for w: int in Logbook.WINDOWS:
		var best := book.record(w)
		var late: float = book.record_since(w, since)[0]
		table.add_child(UI._label(Logbook.WINDOWS[w], 18, SOFT))
		table.add_child(UI._label("%d W" % roundi(best) if best > 0.0 else "–", 22))
		table.add_child(UI._label(Lang.t("%.1f", (best / weight)) if best > 0.0 else "–", 18))
		table.add_child(UI._label("%d W" % roundi(late) if late > 0.0 else "–", 18))
	var fit := book.shape(42, today)
	var tired := book.shape(7, today)
	var night := polar.last_night()
	var beat := book.beat_trend(today)
	state_text.text = (Lang.t("Last night: %s\n", Polar.NIGHTS[night]) if night > 0 else "") + Lang.t("Fitness %d     Tiredness %d\n%s", [roundi(fit), roundi(tired), "Ride a few times with a power meter to see how you are doing." if fit < 3.0 else "Fresh: a good day for something hard." if tired < fit * 0.85 else "In balance: you are keeping your fitness." if tired < fit * 1.2 else "Building up: good training, but plan a rest." if tired < fit * 1.5 else "Very tired: give yourself a rest."])
	if beat[0] > 0.0: state_text.text += Lang.t("\n%.2f watts for each heartbeat%s", [beat[0], "" if beat[1] <= 0.0 else Lang.t(", %+.0f %% against the weeks before%s", [(beat[0] / beat[1] - 1.0) * 100.0, ": your heart does the same with less" if beat[0] > beat[1] * 1.02 else ""])])


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

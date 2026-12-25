extends Control
## Makes and changes own workouts: rows of steady, ramp and interval pieces, with a picture of the result.
signal closed
signal saved(id: String)

const SOFT := Color("b9c4ff")
## kind -> [label, fields as [unit, least, most, step, first value]]
const KINDS := {
	"steady": ["Steady", [["min", 0.5, 240, 0.5, 10], ["%", 30, 200, 1, 70], ["rpm", 0, 130, 5, 0]]],
	"ramp": ["Ramp", [["min", 0.5, 120, 0.5, 8], ["%", 30, 200, 1, 45], ["to %", 30, 200, 1, 75], ["rpm", 0, 130, 5, 0]]],
	"repeat": ["Intervals", [["times", 1, 40, 1, 5], ["s hard", 5, 3600, 5, 180], ["%", 30, 250, 1, 110], ["s easy", 5, 1800, 5, 150], ["%", 30, 120, 1, 50], ["rpm", 0, 130, 5, 0]]],
}

var known := OptionButton.new()
var title := LineEdit.new()
var rows := VBoxContainer.new()
var picture := Picture.new()
var info := UI._label("", 16, SOFT)
var files := FileDialog.new()
var remove := Button.new()
var save := Button.new()
var done := Button.new()
var ftp := 200.0
var _id := ""


## The workout as bars over time, coloured by zone.
class Picture extends Control:
	var steps := []

	func _init() -> void:
		custom_minimum_size = Vector2(400, 110)

	func _draw() -> void:
		var total := 0.0
		var top := 1.1
		for s: Array in steps:
			total += s[1]
			top = maxf(top, maxf(s[2], s[3]) * 1.05)
		var x := 0.0
		for s: Array in steps:
			var wide: float = size.x * s[1] / total
			var mean: float = (s[2] + s[3]) / 2.0
			var colour: Color = UI.ZONE_COLORS[[0.56, 0.76, 0.91, 1.06].bsearch(mean, false)]
			var right := x + maxf(wide - 2.0, 1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(x, size.y), Vector2(x, size.y * (1.0 - maxf(s[2], 0.05) / top)), Vector2(right, size.y * (1.0 - maxf(s[3], 0.05) / top)), Vector2(right, size.y)]), colour)
			x += wide
		if not steps.is_empty():
			var y := size.y * (1.0 - 1.0 / top)
			draw_dashed_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.5), 1.0, 5.0)
			draw_string(get_theme_default_font(), Vector2(4, y - 4.0), "FTP", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SOFT)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var style := UI._box(Color("1a1c45"))
	style.set_content_margin_all(36)
	var panel := UI._panel(style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var line := HBoxContainer.new()
	var head := UI._label("OWN WORKOUTS", 36)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(head)
	var bring := Button.new()
	bring.text = "Open a .zwo file"
	bring.tooltip_text = "The format that most training programs and websites can write"
	bring.pressed.connect(files.popup_centered)
	line.add_child(bring)
	done.text = "Close  (Esc)"
	done.pressed.connect(close)
	line.add_child(done)
	col.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	known.item_selected.connect(func(i: int) -> void: load_workout(known.get_item_metadata(i)))
	known.custom_minimum_size.x = 260
	row.add_child(known)
	title.placeholder_text = "Name"
	title.max_length = 40
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(_t: String) -> void: refresh())
	row.add_child(title)
	remove.text = "Move to the bin"
	remove.pressed.connect(_remove)
	row.add_child(remove)
	save.text = "Save and use"
	save.add_theme_stylebox_override("normal", UI._box(UI.RED, 0.12))
	save.add_theme_stylebox_override("hover", UI._box(Color("ff6474"), 0.12))
	save.pressed.connect(_save)
	row.add_child(save)
	col.add_child(row)
	col.add_child(picture)
	col.add_child(info)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	col.add_child(scroll)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 10)
	more.add_child(UI._label("Add", 17))
	for k: String in KINDS:
		var b := Button.new()
		b.text = KINDS[k][0]
		b.pressed.connect(func() -> void:
			add_row(k)
			refresh())
		more.add_child(b)
	more.add_child(UI._label("Shares are of your FTP. 0 rpm: any cadence.", 15, SOFT))
	col.add_child(more)
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	files.use_native_dialog = true
	files.filters = ["*.zwo,*.ZWO;Workouts"]
	files.title = "Open a workout"
	files.size = Vector2i(900, 600)
	files.file_selected.connect(bring_file)
	add_child(files)


func open(id: String, watts: float) -> void:
	ftp = watts
	_list(id)
	load_workout(known.get_selected_metadata())
	show()
	title.grab_focus()


func _list(id: String) -> void:
	known.clear()
	known.add_item("New workout")
	known.set_item_metadata(0, "")
	for o in OwnWorkouts.ids():
		if Workout.entry(o).is_empty(): continue
		known.add_item(Workout.entry(o)[0])
		known.set_item_metadata(-1, o)
		if o == id: known.select(known.item_count - 1)


func bring_file(path: String) -> void:
	var id := OwnWorkouts.bring(path)
	if id == "":
		info.text = "There is no workout in this file that the game understands."
		return
	_list(id)
	load_workout(id)
	saved.emit(id)


func load_workout(id: String) -> void:
	_id = id
	for c in rows.get_children(): c.free()
	remove.visible = id != ""
	if id == "":
		title.text = ""
		add_row("ramp", [8, 45, 75, 0])
		add_row("repeat", [5, 180, 110, 150, 50, 0])
		add_row("ramp", [5, 55, 40, 0])
	else:
		title.text = Workout.name_of(id)
		for s: Array in Workout.entry(id)[2]:
			if s[0] is int: add_row("repeat", [s[0], s[1][1], s[1][2] * 100, s[2][1], s[2][2] * 100, _rpm(s[1])])
			elif is_equal_approx(s[2], s[3]): add_row("steady", [s[1] / 60.0, s[2] * 100, _rpm(s)])
			else: add_row("ramp", [s[1] / 60.0, s[2] * 100, s[3] * 100, _rpm(s)])
	refresh()


static func _rpm(s: Array) -> int:
	return (s[4].rpm[0] + s[4].rpm[1]) / 2 if s.size() > 4 and s[4].has("rpm") else 0


func add_row(kind: String, values := []) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.set_meta("kind", kind)
	var name := UI._label(KINDS[kind][0], 17)
	name.custom_minimum_size.x = 90
	row.add_child(name)
	var fields := []
	for i in KINDS[kind][1].size():
		var f: Array = KINDS[kind][1][i]
		var box := SpinBox.new()
		box.min_value = f[1]
		box.max_value = f[2]
		box.step = f[3]
		if f[0] == "to %":
			box.prefix = Lang.t("to")
			box.suffix = "%"
		else: box.suffix = Lang.t(f[0])
		box.custom_minimum_size.x = 144 if f[0].length() > 3 else 108
		box.value = values[i] if i < values.size() else f[4]
		box.value_changed.connect(func(_v: float) -> void: refresh())
		if f[3] < 1.0: UI.halves(box)
		row.add_child(box)
		fields.append(box)
	row.set_meta("fields", fields)
	row.add_spacer(false)
	for way: Array in [["up", -1], ["down", 1], ["remove", 0]]:
		var b := Button.new()
		b.text = {"up": "↑", "down": "↓", "remove": "×"}[way[0]]
		b.tooltip_text = way[0].capitalize()
		b.pressed.connect(func() -> void:
			if way[1] == 0:
				rows.remove_child(row)
				row.queue_free()
			else: rows.move_child(row, clampi(row.get_index() + way[1], 0, rows.get_child_count() - 1))
			refresh())
		row.add_child(b)
	rows.add_child(row)


## The rows as steps, in the way that Workout.LIST has them.
func steps() -> Array:
	var out := []
	for row in rows.get_children():
		var v: Array = row.get_meta("fields").map(func(b: SpinBox) -> float: return b.value)
		var rpm := func(x: float) -> Dictionary: return {rpm = [int(x) - 5, int(x) + 5]} if x >= 40.0 else {}
		match row.get_meta("kind"):
			"steady":
				var p: float = v[1] / 100.0
				out.append(["Hard" if p >= 1.0 else "Tempo" if p >= 0.85 else "Steady" if p >= 0.62 else "Easy", v[0] * 60.0, p, p, rpm.call(v[2])])
			"ramp": out.append(["Warm up" if row.get_index() == 0 else "Cool down" if row.get_index() == rows.get_child_count() - 1 else "Ramp", v[0] * 60.0, v[1] / 100.0, v[2] / 100.0, rpm.call(v[3])])
			"repeat": out.append([int(v[0]), ["Hard" if v[2] >= 95.0 else "Tempo", v[1], v[2] / 100.0, v[2] / 100.0, rpm.call(v[5])], ["Easy", v[3], v[4] / 100.0, v[4] / 100.0, {}]])
	return out


func refresh() -> void:
	picture.steps.clear()
	var time := 0.0
	var load := 0.0
	for s: Array in steps():
		for k: int in s[0] if s[0] is int else 1: picture.steps.append_array(s.slice(1) if s[0] is int else [s])
	for s: Array in picture.steps:
		time += s[1]
		load += pow((s[2] + s[3]) / 2.0, 2.0) * s[1] / 36.0
	picture.queue_redraw()
	info.text = Lang.t("%d min   ·   load about %d   ·   at your FTP of %d W", [roundi(time / 60.0), roundi(load), roundi(ftp)])
	save.disabled = title.text.strip_edges() == "" or time < 30.0 or time > 8 * 3600.0
	save.tooltip_text = "Give it a name first" if title.text.strip_edges() == "" else ""


func _save() -> void:
	var id := OwnWorkouts.write(title.text.strip_edges(), steps())
	if id == "":
		info.text = "The workout could not be saved."
		return
	saved.emit(id)
	close()


func _remove() -> void:
	if _id == "": return
	if OS.move_to_trash(ProjectSettings.globalize_path(OwnWorkouts.file_of(_id))) != OK:
		info.text = "It could not be moved to the bin."
		return
	OwnWorkouts._known.erase(_id)
	_list("")
	load_workout("")
	saved.emit("")


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

extends Control
## One ride in detail: power, pulse and height over time, time in each zone, the way it went. And the list of all rides.
signal closed

const SOFT := Color("b9c4ff")
const HEAD := Color("8fd0ff")

var book: Logbook
var zones := {}
var head := UI._label("", 32)
var facts := UI._label("", 17)
var more := UI._label("", 15, SOFT)
var list := ItemList.new()
var chart := Lines.new()
var trace := Trace.new()
var power_zones := Zones.new()
var heart_zones := Zones.new()
var none := UI._label("", 17, SOFT)
var body := HBoxContainer.new()
var picture := TextureRect.new()          # taken on the way, see album.gd
var done := Button.new()
var _shown := []


## Three small charts over the same time. The mouse shows the values of a moment.
class Lines extends Control:
	signal pointed(share: float)
	const LEFT := 44.0
	const RIGHT := 64.0
	const PARTS := [["Power", "W", 2, Color("3987e5")], ["Heart rate", "bpm", 4, Color("e66767")], ["Height", "m", 7, Color("8d93c7")]]
	var points := []
	var ftp := 0.0
	var over := -1.0
	var _rows := []                    # [name, unit, colour, values, low, high]

	func _init() -> void:
		custom_minimum_size = Vector2(420, 260)
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_EXPAND_FILL
		mouse_exited.connect(func() -> void:
			over = -1.0
			pointed.emit(-1.0)
			queue_redraw())

	func show_points(p: Array, f: float) -> void:
		points = p
		ftp = f
		_rows.clear()
		for part: Array in PARTS:
			var values := PackedFloat32Array()
			var n := mini(points.size(), 400)
			var low := INF
			var high := -INF
			for i in n:
				var a := i * points.size() / n
				var b := maxi((i + 1) * points.size() / n, a + 1)
				if part[2] == 2: a = maxi(b - 10, mini(a, b - 1)) if b - a < 10 else a           # power jumps: at least ten seconds
				var sum := 0.0
				for k in range(a, b): sum += points[k][part[2]]
				var v := sum / (b - a)
				values.append(v)
				if part[2] != 4 or v > 0.0:
					low = minf(low, v)
					high = maxf(high, v)
			if high <= 0.0 and part[2] != 7: continue
			if part[2] == 2: low = 0.0
			elif part[2] == 7:
				var room := maxf(40.0 - (high - low), 0.0)
				low -= room * 0.3
				high += room * 0.7
			else:
				low = floorf(low / 20.0) * 20.0
				high = maxf(high, low + 40.0)
			_rows.append([part[0], part[1], part[3], values, low, high * 1.04 if part[2] == 2 else high])
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion and not points.is_empty():
			over = clampf((e.position.x - LEFT) / (size.x - LEFT - RIGHT), 0.0, 1.0)
			pointed.emit(over)
			queue_redraw()

	func _draw() -> void:
		if _rows.is_empty(): return
		var font := get_theme_default_font()
		var wide := size.x - LEFT - RIGHT
		var bottom := size.y - 20.0
		var each := (bottom - 14.0 * _rows.size()) / _rows.size()
		var y := 0.0
		for r: Array in _rows:
			y += 14.0
			draw_string(font, Vector2(LEFT, y - 1.0), Lang.t(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SOFT)
			var top := y + 6.0
			var tall := each - 12.0
			for g in 2:
				var v: float = lerpf(r[4], r[5], g)
				var gy := top + tall * (1.0 - g)
				draw_line(Vector2(LEFT, gy), Vector2(LEFT + wide, gy), Color(1, 1, 1, 0.12), 1.0)
				draw_string(font, Vector2(0, gy + 4.0), str(roundi(v)), HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 8.0, 14, Color(SOFT, 0.9))
			var n: int = r[3].size()
			var line := PackedVector2Array()
			for i in n:
				var v: float = r[3][i]
				if r[0] == "Heart rate" and v <= 0.0:
					if line.size() > 1: draw_polyline(line, r[2], 2.0, true)
					line.clear()
					continue
				line.append(Vector2(LEFT + wide * i / maxf(n - 1, 1), top + tall * (1.0 - clampf((v - r[4]) / maxf(r[5] - r[4], 0.1), 0.0, 1.0))))
			if line.size() > 1:
				if r[0] == "Height":
					var area := line.duplicate()
					area.append(Vector2(line[-1].x, top + tall))
					area.append(Vector2(line[0].x, top + tall))
					if not Geometry2D.triangulate_polygon(area).is_empty(): draw_colored_polygon(area, Color(r[2], 0.25))
				draw_polyline(line, r[2], 2.0, true)
			if r[0] == "Power" and ftp > r[4] and ftp < r[5]:
				var fy: float = top + tall * (1.0 - (ftp - r[4]) / (r[5] - r[4]))
				draw_dashed_line(Vector2(LEFT, fy), Vector2(LEFT + wide, fy), Color(1, 1, 1, 0.45), 1.0, 5.0)
				draw_string(font, Vector2(LEFT + wide + 6.0, fy + 4.0), "FTP", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SOFT)
			if over >= 0.0:
				var i := roundi(over * (n - 1))
				var v: float = r[3][i]
				var p := Vector2(LEFT + wide * i / maxf(n - 1, 1), top + tall * (1.0 - clampf((v - r[4]) / maxf(r[5] - r[4], 0.1), 0.0, 1.0)))
				draw_line(Vector2(p.x, top), Vector2(p.x, top + tall), Color(1, 1, 1, 0.4), 1.0)
				draw_circle(p, 5.0, Color("1a1c45"))
				draw_circle(p, 4.0, r[2])
				draw_string(font, Vector2(LEFT + wide + 6.0, top + tall / 2.0 + 20.0), "%d %s" % [roundi(v), Lang.t(r[1])], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
			y += each
		var long := points.size()
		var step := 60
		for s: int in [60, 120, 300, 600, 900, 1800, 3600]:
			step = s
			if long / s <= 8: break
		for t in range(0, long, step):
			draw_string(font, Vector2(LEFT + wide * t / long - 30.0, size.y - 4.0), Lang.t("%d min", (t / 60)), HORIZONTAL_ALIGNMENT_CENTER, 60.0, 14, SOFT)
		if over >= 0.0:
			var t := int(over * (long - 1))
			draw_string(font, Vector2(LEFT + wide - 200.0, 13.0), Lang.t("%s   %.1f km", [UI.clock(t), points[t][1] / 1000.0]), HORIZONTAL_ALIGNMENT_RIGHT, 200.0, 14, Color.WHITE)


## The way seen from above, and where the rider was at the moment under the mouse.
class Trace extends Control:
	var line := PackedVector2Array()
	var at := -1.0

	func _init() -> void:
		custom_minimum_size = Vector2(260, 190)

	func show_points(points: Array) -> void:
		line.clear()
		if points.is_empty(): return
		var k := cos(deg_to_rad(points[0][8]))
		for i in range(0, points.size(), maxi(points.size() / 500, 1)): line.append(Vector2(points[i][9] * k, -points[i][8]) * 111320.0)
		queue_redraw()

	func _draw() -> void:
		if line.size() < 2: return
		var box := Rect2(line[0], Vector2.ZERO)
		for p in line: box = box.expand(p)
		var s := minf((size.x - 20.0) / maxf(box.size.x, 50.0), (size.y - 20.0) / maxf(box.size.y, 50.0))
		var out := PackedVector2Array()
		for p in line: out.append(size / 2.0 + (p - box.get_center()) * s)
		draw_polyline(out, Color("56e6a3"), 2.5, true)
		draw_circle(out[0], 5.0, Color.WHITE)
		if at >= 0.0:
			var p := out[roundi(at * (out.size() - 1))]
			draw_circle(p, 7.0, Color("171329"))
			draw_circle(p, 5.0, UI.RED)


## Minutes in each of the five zones.
class Zones extends Control:
	var seconds := PackedInt32Array([0, 0, 0, 0, 0])
	var title := ""
	var limits := []

	func _init() -> void:
		custom_minimum_size = Vector2(260, 118)

	func _draw() -> void:
		var font := get_theme_default_font()
		draw_string(font, Vector2(0, 12), Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SOFT)
		var most := 1
		for s in seconds: most = maxi(most, s)
		for i in 5:
			var y := 20.0 + i * 19.0
			draw_string(font, Vector2(0, y + 12.0), "Z%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
			draw_string(font, Vector2(24, y + 12.0), Lang.t("from %d", limits[i - 1]) if i > 0 else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(SOFT, 0.9))
			var long := (size.x - 162.0) * seconds[i] / most
			if seconds[i] > 0:
				var b := StyleBoxFlat.new()
				b.bg_color = UI.ZONE_COLORS[i]
				b.corner_radius_top_right = 4
				b.corner_radius_bottom_right = 4
				draw_style_box(b, Rect2(90, y + 1.0, maxf(long, 2.0), 13.0))
			draw_string(font, Vector2(90 + maxf(long, 0.0) + 8.0, y + 12.0), UI.clock(seconds[i]) if seconds[i] > 0 else "–", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var style := UI._box(Color("1a1c45"))
	style.set_content_margin_all(30)
	style.content_margin_bottom = 44
	var panel := UI._panel(style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var line := HBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.clip_text = true
	line.add_child(head)
	done.text = "Close  (Esc)"
	done.pressed.connect(close)
	line.add_child(done)
	col.add_child(line)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 24)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(both)
	list.custom_minimum_size.x = 250
	list.add_theme_font_size_override("font_size", 15)
	list.item_selected.connect(func(i: int) -> void: _show(_shown[i]))
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	side.add_child(list)
	picture.custom_minimum_size = Vector2(250, 141)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	side.add_child(picture)
	both.add_child(side)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	both.add_child(right)
	right.add_child(facts)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(more)
	none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(none)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	right.add_child(body)
	body.add_child(chart)
	var sides := VBoxContainer.new()
	sides.add_theme_constant_override("separation", 12)
	body.add_child(sides)
	sides.add_child(trace)
	sides.add_child(power_zones)
	sides.add_child(heart_zones)
	chart.pointed.connect(func(s: float) -> void:
		trace.at = s
		trace.queue_redraw())


## when: the ride to show first, 0 for the latest.
func open(from: Logbook, with_zones: Dictionary, when := 0) -> void:
	book = from
	zones = with_zones
	_shown = book.rides.duplicate()
	_shown.reverse()
	list.clear()
	var at := 0
	for i in _shown.size():
		var r: Dictionary = _shown[i]
		var t := Time.get_datetime_dict_from_unix_time(int(r.when) + int(Time.get_time_zone_from_system().bias) * 60)
		list.add_item("%d.%d.   %s   %s" % [t.day, t.month, UI.clock(r.seconds), _title(r)])
		if r.when == when: at = i
	show()
	if _shown.is_empty():
		head.text = "NO RIDES YET"
		facts.text = ""
		more.text = ""
		none.text = "Your rides will be listed here."
		none.show()
		body.hide()
	else:
		list.select(at)
		list.ensure_current_is_visible()
		_show(_shown[at])
	done.grab_focus()


static func _title(r: Dictionary) -> String:
	if r.has("sport"): return Lang.t(str(r.sport).capitalize())
	if r.get("plan", "") != "" and Workout.name_of(r.plan) != "": return Lang.t(Workout.name_of(r.plan))
	return Lang.route(r.get("route", "%.0f km" % (r.metres / 1000.0)))


func _show(r: Dictionary) -> void:
	var t := Time.get_datetime_dict_from_unix_time(int(r.when) + int(Time.get_time_zone_from_system().bias) * 60)
	head.text = "%d.%d.%d  %d:%02d   %s" % [t.day, t.month, t.year, t.hour, t.minute, Lang.route(r.route) if r.has("route") else _title(r)]
	var file := Logbook.file_for(r)
	var points := Logbook.read(file) if file != "" else []
	var parts := [Lang.t("%.1f km", (r.metres / 1000.0)), UI.clock(r.seconds)]
	if r.metres > 0.0: parts.append(Lang.t("%.1f km/h", (r.metres / maxf(r.seconds, 1.0) * 3.6)))
	if r.get("climb", 0.0) > 0.0: parts.append(Lang.t("%d m climbing", roundi(r.climb)))
	if not points.is_empty():
		var sum := [0.0, 0.0, 0.0, 0.0, 0.0]
		for p: Array in points:
			sum[0] += p[2]
			if p[3] > 0:
				sum[1] += p[3]
				sum[2] += 1.0
			if p[4] > 0:
				sum[3] += p[4]
				sum[4] += 1.0
		parts.append("%d W" % roundi(sum[0] / points.size()))
		if sum[2] > 0.0: parts.append(Lang.t("%d rpm", roundi(sum[1] / sum[2])))
		if sum[4] > 0.0: parts.append(Lang.t("%d bpm", roundi(sum[3] / sum[4])))
	if r.load > 0.0: parts.append(Lang.t("load %d", roundi(r.load)))
	facts.text = "   ·   ".join(parts)
	more.text = "\n".join(remarks(r))
	more.visible = more.text != ""
	none.visible = points.size() < 10
	picture.texture = Album.of(file)
	picture.visible = picture.texture != null
	none.text = "This workout was recorded by your watch; only its summary is known here." if r.has("sport") else "The file of this ride is gone."
	body.visible = points.size() >= 10
	if points.size() < 10: return
	chart.show_points(points, r.get("ftp", 0.0))
	trace.show_points(points)
	for pair: Array in [[power_zones, "power", 2, "TIME IN POWER ZONES"], [heart_zones, "heart", 4, "TIME IN PULSE ZONES"]]:
		var z: Zones = pair[0]
		z.title = pair[3]
		z.limits = zones[pair[1]]
		z.seconds = time_in(points, pair[2], zones[pair[1]])
		z.visible = z.seconds.count(0) < 5
		z.queue_redraw()


static func time_in(points: Array, column: int, limits: Array) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0, 0, 0])
	for p: Array in points: if p[column] > 0: out[limits.bsearch(int(p[column]), false)] += 1
	return out


## What there is to say about a ride, in words.
static func remarks(r: Dictionary) -> Array:
	var out := []
	var did: String = Workout.name_of(r.get("did", r.get("plan", "")))
	var ratings: Array = r.get("ratings", [])
	if did != "":
		var text := Lang.t(did)
		if absf(r.get("ease", 1.0) - 1.0) > 0.005: text += Lang.t(" at %d %%", roundi(r.ease * 100.0))
		if r.get("plan", "") == "": text += Lang.t(", not finished")
		if not ratings.is_empty(): text += "     " + Lang.t("Intervals") + "  " + "   ".join(ratings.map(func(x: Dictionary) -> String: return "%d W %s" % [roundi(x.watts), Lang.t(Workout.WORDS[x.grade])]).slice(0, 6)) + ("   …" if ratings.size() > 6 else "")
		out.append(text)
	if not r.get("real", true): out.append(Lang.t("Simulated power: it counts as time and distance only."))
	if r.get("beat", 0.0) > 0.0:
		var text := Lang.t("%.2f watts for each heartbeat in the steady parts", r.beat)
		if r.get("drift", 0.0) != 0.0: text += ". " + (Lang.t("Your pulse stayed calm to the end: good endurance.") if r.drift < 0.05 else Lang.t("In the second half your heart had to work %d %% more for the same power. Long steady rides improve that; so does drinking enough.", roundi(r.drift * 100.0)))
		out.append(text)
	return out


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

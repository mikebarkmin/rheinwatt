class_name Radio extends PanelContainer
## The radio: a dial with the stations, one for each style of music, and what is on. The last place on the dial, AUX, is another player
## on this computer, see mpris.gd. T opens it, the arrows tune and change the volume.

signal tuned(channel: String)
signal pressed(what: String)        # "next", "back", "play"
signal wanted(song: int)

const AUX := "aux"
const LOW := 87.5
const HIGH := 108.0
const LINES := {rock = "Rock from the left bank of the Rhine", techno = "Techno from the harbour", synthwave = "Synthwave for the night", drumbass = "Drum and bass from under the city", funk = "Funk, soul and round pedalling"}

var stations := {}                  # channel -> {station, mhz, colour, songs}
var order := PackedStringArray()    # from left to right on the dial
var channel := ""
var loudness := HSlider.new()
var host := CheckButton.new()
var card := PanelContainer.new()    # what is on, shown for a moment during the ride

var _dial := Dial.new()
var _picture := TextureRect.new()
var _title := UI._label("", 24)
var _artist := UI._label("", 17, Color("b9c4ff"))
var _station := UI._label("", 19)
var _line := UI._label("", 14, Color("b9c4ff"))
var _buttons := {}                  # what -> Button
var _keys := {}                     # channel -> Button
var _songs := GridContainer.new()
var _small := TextureRect.new()
var _small_title := UI._label("", 17)
var _small_artist := UI._label("", 14, Color("b9c4ff"))
var _sheets := {}                   # style -> texture
var _covers := {}
var _listed := ""                   # whose songs are shown
var _known := ""                    # what the card has shown
var _left := 0.0
var _hiss := AudioStreamPlayer.new()


func _init() -> void:
	visible = false
	for c: CanvasItem in [self, card]: c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var back := UI._box(Color("171c44", 0.97))
	back.set_corner_radius_all(14)
	back.set_content_margin_all(20)
	back.border_color = Color("3b459a")
	back.set_border_width_all(3)
	add_theme_stylebox_override("panel", back)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	for id in Music.genres():
		var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [Music.FOLDER, id]))
		stations[id] = about
		order.append(id)
	var by := Array(order)
	by.sort_custom(func(a: String, b: String) -> bool: return stations[a].mhz < stations[b].mhz)
	order = PackedStringArray(by)
	if Mpris.possible(): order.append(AUX)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	_dial.radio = self
	_dial.custom_minimum_size = Vector2(640, 74)
	col.add_child(_dial)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	for id in order + PackedStringArray([""]):
		var b := Button.new()
		b.text = "Off" if id == "" else "Player" if id == AUX else Music.name_of(id)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 15)
		for look: String in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(look, UI._box(colour_of(id).darkened(0.35), 0.12))
		if id == AUX: b.tooltip_text = "Spotify or another music player on this computer"
		b.pressed.connect(func() -> void: tune(id))
		_keys[id] = b
		keys.add_child(b)
	col.add_child(keys)
	var now := HBoxContainer.new()
	now.add_theme_constant_override("separation", 18)
	_picture.custom_minimum_size = Vector2(190, 190)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	now.add_child(_picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	for l: Label in [_station, _line, _title, _artist]:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(l)
	for l: Label in [_station, _title, _artist, _small_title, _small_artist]: l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.clip_text = false
	_line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for e: Array in [["back", "Previous track"], ["play", "Play or pause"], ["next", "Next track  (N)"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(54, 42)
		b.tooltip_text = e[1]
		b.pressed.connect(func() -> void: pressed.emit(e[0]))
		b.draw.connect(_sign.bind(b, e[0]))
		_buttons[e[0]] = b
		row.add_child(b)
	loudness.max_value = 100
	loudness.step = 5
	loudness.value = 60
	loudness.focus_mode = Control.FOCUS_NONE
	loudness.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loudness.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loudness.tooltip_text = "How loud the music is beside the other sounds"
	row.add_child(loudness)
	host.text = "Host"
	host.focus_mode = Control.FOCUS_NONE
	host.button_pressed = true
	host.tooltip_text = "Livia says what is on, and a word or two about your ride"
	row.add_child(host)
	words.add_child(row)
	now.add_child(words)
	col.add_child(now)
	_songs.columns = 8
	_songs.add_theme_constant_override("h_separation", 8)
	_songs.add_theme_constant_override("v_separation", 8)
	col.add_child(_songs)

	var glass := UI._box(UI.GLASS)
	glass.set_content_margin_all(8)
	glass.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", glass)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 12)
	_small.custom_minimum_size = Vector2(64, 64)
	_small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_small.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	both.add_child(_small)
	var two := VBoxContainer.new()
	two.alignment = BoxContainer.ALIGNMENT_CENTER
	two.add_theme_constant_override("separation", 0)
	for l: Label in [_small_title, _small_artist]:
		l.custom_minimum_size.x = 190
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		two.add_child(l)
	both.add_child(two)
	card.add_child(both)
	_hiss.stream = _noise()
	_hiss.volume_db = -24.0
	add_child(_hiss)


func open(yes: bool) -> void:
	visible = yes
	if not yes: return
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	if get_parent().menu.visible: position.x += UI.MENU_WIDE / 2.0       # beside the menu, not on it


func tune(to: String) -> void:
	if to == channel: return
	if is_inside_tree() and to != "": _hiss.play()
	tuned.emit(to)


func step(way: int) -> void:
	var at := order.find(channel)
	tune(order[posmod(at + way, order.size())] if at >= 0 else order[0 if way > 0 else order.size() - 1])


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is not InputEventKey or not event.pressed: return
	match event.keycode:
		KEY_T, KEY_ESCAPE: open(false)
		KEY_LEFT: step(-1)
		KEY_RIGHT: step(1)
		KEY_UP: loudness.value += 5
		KEY_DOWN: loudness.value -= 5
		KEY_N: pressed.emit("next")
		_: return
	get_viewport().set_input_as_handled()


## What is on: title, artist, cover (or null), which song of the station it is, whether it plays, the name of another player.
func show_now(to: String, title: String, artist: String, cover: Texture2D, song: int, playing: bool, player := "") -> void:
	if to != channel:
		channel = to
		_dial.moved = 0.0
	if visible:
		var about: Dictionary = stations.get(channel, {})
		_station.text = Lang.t("%s   %.1f MHz", [about.station, about.mhz]) if not about.is_empty() else player if channel == AUX and player != "" else ""
		_station.add_theme_color_override("font_color", colour_of(channel))
		_line.text = LINES.get(channel, "") if channel != AUX else "It plays at its own tempo and does not follow your ride." if player != "" else "Start Spotify or another music player and it shows up here."
		_title.text = title
		_artist.text = artist
		_picture.texture = cover
		_picture.visible = channel != ""
		for what: String in _buttons:
			_buttons[what].disabled = channel == "" or channel == AUX and player == ""
			_buttons[what].visible = what != "play" or channel == AUX
		_buttons.play.set_meta("on", playing)
		_buttons.play.queue_redraw()
		for id: String in _keys: _keys[id].set_pressed_no_signal(id == channel)
		loudness.editable = channel != AUX
		host.disabled = channel == AUX
		_list(song)
	var what := "%s|%s|%s" % [channel, title, artist]
	if what != _known and playing and title != "":
		_known = what
		_small.texture = cover
		_small_title.text = title
		_small_artist.text = artist
		_left = 7.0
	elif _small.texture != cover and what == _known: _small.texture = cover       # it came later


func _process(dt: float) -> void:
	_left -= dt
	card.modulate.a = move_toward(card.modulate.a, 1.0 if _left > 0.0 and not visible else 0.0, dt * 3.0)
	card.visible = card.modulate.a > 0.0
	card.pivot_offset = card.size


func colour_of(id: String) -> Color:
	return Color(stations[id].colour) if stations.has(id) else Color("1ed760") if id == AUX else Color("8a90b8")


## The sheet of a style has four by four covers.
func cover(id: String, song: int) -> Texture2D:
	var key := "%s %d" % [id, song]
	if _covers.has(key): return _covers[key]
	if not _sheets.has(id):
		var path := Music.FOLDER + "/covers/" + id + ".webp"
		_sheets[id] = load(path) if ResourceLoader.exists(path) else null
	if _sheets[id] == null or song < 0: return null
	var t := AtlasTexture.new()
	t.atlas = _sheets[id]
	var side: float = _sheets[id].get_width() / 4.0
	t.region = Rect2(song % 4 * side, song / 4 * side, side, side)
	_covers[key] = t
	return t


## The songs of the station as small covers to choose from.
func _list(song: int) -> void:
	if _listed != channel:
		_listed = channel
		for c in _songs.get_children():
			_songs.remove_child(c)
			c.queue_free()
		if stations.has(channel):
			for i: int in stations[channel].songs.size():
				var b := TextureButton.new()
				b.texture_normal = cover(channel, i)
				b.ignore_texture_size = true
				b.stretch_mode = TextureButton.STRETCH_SCALE
				b.custom_minimum_size = Vector2(73, 73)
				b.focus_mode = Control.FOCUS_NONE
				b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				b.tooltip_text = "%s\n%s" % stations[channel].songs[i]
				b.pressed.connect(func() -> void: wanted.emit(i))
				b.draw.connect(func() -> void:
					if b.get_meta("on", false): b.draw_rect(Rect2(Vector2.ZERO, b.size), Color.WHITE, false, 5.0)
					elif b.is_hovered(): b.draw_rect(Rect2(Vector2.ZERO, b.size), colour_of(channel), false, 4.0))
				_songs.add_child(b)
		reset_size.call_deferred()
	for i in _songs.get_child_count():
		var b := _songs.get_child(i)
		if b.get_meta("on", false) != (i == song):
			b.set_meta("on", i == song)
			b.queue_redraw()


func _sign(b: Button, what: String) -> void:
	var c := b.size / 2.0
	var ink := Color("8a90b8") if b.disabled else Color.WHITE
	var way := -1.0 if what == "back" else 1.0
	if what == "play" and b.get_meta("on", false):
		for x: float in [-8.0, 3.0]: b.draw_rect(Rect2(c + Vector2(x, -9), Vector2(5, 18)), ink)
		return
	var tip := PackedVector2Array([c + Vector2(-7 * way, -9), c + Vector2(8 * way, 0), c + Vector2(-7 * way, 9)])
	b.draw_colored_polygon(tip, ink)
	if what != "play": b.draw_rect(Rect2(c + Vector2(8 * way - (4 if way < 0 else 0), -9), Vector2(4, 18)), ink)


## Between two stations.
static func _noise() -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_8_BITS
	s.mix_rate = 16000
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var data := PackedByteArray()
	var soft := 0.0
	for i in 7200:
		soft = lerpf(soft, r.randf_range(-1.0, 1.0), 0.55)
		var whistle := 0.25 * sin(i * i * 0.00003)
		data.append(int((soft + whistle) * 90.0 * sin(PI * i / 7200.0)) & 0xff)
	s.data = data
	return s


class Dial extends Control:
	var radio: Radio
	var moved := 1.0
	var _at := 98.0

	func _place(mhz: float) -> float:
		return remap(mhz, LOW, HIGH, 24.0, size.x - (90.0 if AUX in radio.order else 24.0))

	func _where(id: String) -> float:
		return size.x - 36.0 if id == AUX else _place(radio.stations[id].mhz)

	func _process(dt: float) -> void:
		if not is_visible_in_tree(): return
		var to := _where(radio.channel) if radio.channel in radio.order else 8.0
		_at = lerpf(_at, to, 1.0 - exp(-dt * 9.0))
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var best := radio.order[0]
			for id in radio.order: if absf(_where(id) - event.position.x) < absf(_where(best) - event.position.x): best = id
			radio.tune(best)

	func _draw() -> void:
		var font := get_theme_default_font()
		draw_rect(Rect2(Vector2.ZERO, size), Color("0c0f2b"))
		var glow := radio.colour_of(radio.channel)
		for i in 5: draw_rect(Rect2(_at - 60.0 + i * 12.0, 0, 120.0 - i * 24.0, size.y), Color(glow, 0.05))
		for i in range(88, 109):
			var x := _place(i)
			draw_line(Vector2(x, size.y - (26 if i % 4 == 0 else 14)), Vector2(x, size.y - 6), Color("b9c4ff", 0.7), 2.0)
			if i % 4 == 0: draw_string(font, Vector2(x - 20, size.y - 32), str(i), HORIZONTAL_ALIGNMENT_CENTER, 40, 13, Color("b9c4ff"))
			if i < 108: draw_line(Vector2((x + _place(i + 1)) / 2.0, size.y - 11), Vector2((x + _place(i + 1)) / 2.0, size.y - 6), Color("b9c4ff", 0.4), 1.5)
		for id in radio.order:
			var x := _where(id)
			draw_circle(Vector2(x, 14), 6.0, radio.colour_of(id))
			if id == AUX: draw_string(font, Vector2(x - 25, size.y - 18), "AUX", HORIZONTAL_ALIGNMENT_CENTER, 50, 15, Color("b9c4ff"))
		draw_rect(Rect2(_at - 2, 3, 4, size.y - 6), Color("ff4d5e"))

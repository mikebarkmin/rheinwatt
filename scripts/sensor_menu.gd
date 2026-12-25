extends ColorRect
## Connection list and metric selectors for the active rider.
signal changed
var sensors: Sensors
var scan := Button.new()
var nearby := OptionButton.new()
var manual := OptionButton.new()
var address := LineEdit.new()
var notice := Label.new()
var rows := VBoxContainer.new()
var selectors := {}
var values := {}
var summary := Button.new()
var next_refresh := 0

const TYPES := [
	["Bluetooth · FTMS / GR7", "ble", "gr7"], ["Bluetooth · Power", "ble", "power"],
	["Bluetooth · Cadence", "ble", "cadence"], ["Bluetooth · Heart", "ble", "hr"],
	["ANT+ · Power", "ant", "power"], ["ANT+ · Heart", "ant", "hr"],
]
const UNITS := {"power": " W", "cadence": " rpm", "hr": " bpm", "resistance": " level"}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("101127bb")
	hide()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("171940")
	style.set_corner_radius_all(16)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 700
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var title := _row(col)
	_label(title, "Sensors", 26)
	_button(title, "Done", close)
	var search := _row(col)
	scan.text = "Scan Bluetooth"
	scan.pressed.connect(_scan)
	search.add_child(scan)
	_trim(nearby)
	nearby.fit_to_longest_item = false
	nearby.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_child(nearby)
	_button(search, "Connect", _connect_nearby)
	var direct := _row(col)
	for entry in TYPES:
		manual.add_item(entry[0])
	direct.add_child(manual)
	address.placeholder_text = "Name, address or ANT+ ID"
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.text_submitted.connect(func(_t): _connect_manual())
	direct.add_child(address)
	_button(direct, "Add manually", _connect_manual)
	_trim(notice)
	notice.add_theme_color_override("font_color", Color("b9c4ff"))
	col.add_child(notice)
	_label(col, "DEVICES", 14)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 148
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	_label(col, "USE FOR", 14)
	for metric in Sensors.METRICS:
		var row := _row(col)
		var label := _label(row, Sensors.METRICS[metric], 17)
		label.custom_minimum_size.x = 136
		label.size_flags_horizontal = Control.SIZE_FILL
		var choice := OptionButton.new()
		_trim(choice)
		choice.fit_to_longest_item = false
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(choice)
		selectors[metric] = choice
		choice.item_selected.connect(_choose.bind(metric))
	_trim(summary)
	summary.tooltip_text = "Find and choose sensors for power, cadence and pulse"
	summary.pressed.connect(open)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row


func _label(parent: Control, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


## Text that is too long ends in three dots instead of in the middle of a letter.
static func _trim(what: Control) -> void:
	what.set("clip_text", true)
	what.set("text_overrun_behavior", TextServer.OVERRUN_TRIM_ELLIPSIS)


func _button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)


func setup(model: Sensors) -> void:
	sensors = model
	sensors.scan_complete.connect(_found)


func open() -> void:
	notice.text = "Wake your sensors, then scan or enter a device manually."
	nearby.clear()
	sensors.connect_devices()
	refresh()
	get_parent().menu.hide()
	show()
	scan.grab_focus()


func close() -> void:
	hide()
	get_parent().menu.show()
	if summary.is_visible_in_tree(): summary.grab_focus()
	changed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _scan() -> void:
	scan.disabled = true
	nearby.clear()
	notice.text = "Searching for Bluetooth cycling sensors…"
	sensors.scan()


func _found(found: Array, error: String) -> void:
	scan.disabled = false
	nearby.clear()
	for device in found:
		var name: String = device.name if device.name else "Sensor"
		var title := "%s · %s" % [name, device.address]
		nearby.add_item(title)
		nearby.set_item_metadata(-1, Sensors.spec_for("ble", device.kinds, device.address, title))
	notice.text = error if error else ("No sensors found. Wake the device and retry." if found.is_empty() else "Choose a device above and press Connect.")


func _connect_nearby() -> void:
	if nearby.selected >= 0:
		add_device(nearby.get_selected_metadata())
	else:
		notice.text = "Scan Bluetooth first or enter the device below."


func _connect_manual() -> void:
	var entry: Array = TYPES[manual.selected]
	var wanted := address.text.strip_edges()
	if wanted.is_empty():
		notice.text = "Enter a device name, address or ANT+ number."
		return
	if entry[1] == "ant" and (not wanted.is_valid_int() or int(wanted) < 1 or int(wanted) > 65535):
		notice.text = "Use an ANT+ number between 1 and 65535."
		return
	if entry[1] == "ant":
		wanted = str(int(wanted))
	add_device(Sensors.spec_for(entry[1], [entry[2]], wanted, entry[0] + " · " + wanted))
	address.clear()


func add_device(spec: Dictionary) -> void:
	for device in sensors.devices.values():
		if device.radio == spec.radio and device.wanted.to_lower() == spec.wanted.to_lower() and (spec.radio == "ble" or device.kinds == spec.kinds):
			notice.text = "Already added. Select its measurements below."
			return
	var key := "%s:%s:%s" % [spec.radio, spec.kinds[0], spec.wanted]
	sensors.devices[key] = spec
	sensors.connect_devices()
	notice.text = "Added. Choose which measurements to use below."
	refresh()


func _remove(key: String) -> void:
	sensors.remove_device(key)
	notice.text = "Removed. Any measurements using this device are now off."
	refresh()


func _choose(index: int, metric: String) -> void:
	sensors.assign(metric, selectors[metric].get_item_metadata(index))
	_summary()


func _summary() -> void:
	var title: String = sensors.devices.get(sensors.power_source, {}).get("label", "Simulated" if sensors.power_source == "sim" else "Off")
	summary.text = Lang.t("Power: %s", title)


func refresh() -> void:
	_summary()
	scan.disabled = sensors._pending
	values.clear()
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	if sensors.devices.is_empty():
		_label(rows, "No devices added for this rider.", 16)
	for key in sensors.devices:
		var row := _row(rows)
		var both := VBoxContainer.new()              # the name has the whole width: with its address it is long
		both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		both.add_theme_constant_override("separation", -2)
		row.add_child(both)
		var label := _label(both, sensors.devices[key].label, 16)
		_trim(label)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.tooltip_text = label.text + " · " + sensors.devices[key].radio.to_upper()
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		var live := _label(both, "Connecting…", 15)
		_trim(live)
		live.add_theme_color_override("font_color", Color("a3e6db"))
		values[key] = live
		_button(row, "Remove", _remove.bind(key))
	for metric in selectors:
		var choice: OptionButton = selectors[metric]
		choice.clear()
		choice.add_item("Off")
		choice.set_item_metadata(-1, "off")
		if metric != "resistance":
			choice.add_item("Simulated")
			choice.set_item_metadata(-1, "sim")
		for key in sensors.devices:
			if Sensors.supports(sensors.devices[key], metric):
				choice.add_item(sensors.devices[key].label)
				choice.set_item_metadata(-1, key)
		for i in choice.item_count:
			if choice.get_item_metadata(i) == sensors.sources[metric]:
				choice.select(i)
	next_refresh = 0


func _process(_dt: float) -> void:
	if not visible or Time.get_ticks_msec() < next_refresh:
		return
	next_refresh = Time.get_ticks_msec() + 250
	for key in values:
		var metrics := PackedStringArray()
		for metric in Sensors.METRICS:
			if sensors._now() - sensors.readings.get(key, {}).get(metric + "_at", -INF) < Sensors.HOLD:
				var number := roundi(sensors.value(key, metric))
				metrics.append(Lang.t("Level %d", number) if metric == "resistance" else str(number) + Lang.t(UNITS[metric]))
		var text: String = "  ·  ".join(metrics) if metrics.size() else Lang.status(sensors.status.get(key, "Searching…"))
		values[key].text = text
		values[key].tooltip_text = text

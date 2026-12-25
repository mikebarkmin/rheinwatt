class_name Sensors extends Node
## Maintain one connection per device. Each metric independently selects its source.

signal scan_complete(found: Array, error: String)
const HOLD := 3.0
const SILENT := 8.0                  # the bridge says every half second that it is there
const METRICS := {"power": "Power", "cadence": "Cadence", "resistance": "Resistance", "hr": "Heart rate"}
const FIELDS := {"power": ["power", "cadence"], "cadence": ["cadence"], "gr7": ["power", "cadence", "resistance"], "hr": ["hr"]}
const DEFAULTS := {"power": "sim", "cadence": "sim", "hr": "sim", "resistance": "off"}

var devices := {}
var sources := DEFAULTS.duplicate()
var status := {}
var readings := {}
var power := 0.0
var cadence := 0.0
var resistance := 0
var heart := 0.0
var sim_power := 180.0
var erg_target := 0
var _erg_status := ""
var _erg_session := ""
var _erg_request := {}
var _sim_heart := 85.0
var _seen := {"power": -INF, "cadence": -INF, "hr": -INF, "resistance": -INF}
var _udp := PacketPeerUDP.new()
var _pid := -1
var _started := 0.0
var _heard := false
var _scan := 0
var _pending := false
var _ant := {}
var bike_id := ""
var _last_heard := 0.0
var _pause := 3.0                    # seconds until the bridge is started again; longer every time
var _again_at := INF
var gr7: bool:
	get: return sources.resistance != "off"
var power_source: String:
	get: return sources.power


static func supports(spec: Dictionary, metric: String) -> bool:
	for kind in spec.kinds:
		if metric in FIELDS[kind]:
			return true
	return false


static func spec_for(radio: String, kinds: Array, wanted: String, title: String) -> Dictionary:
	return {"radio": radio, "kinds": kinds, "wanted": wanted.strip_edges(), "label": title}


func load_profile(data: Dictionary) -> void:
	stop()
	devices = data.get("devices", {}).duplicate(true)
	sources = data.get("sources", DEFAULTS).duplicate()
	if data.has("sources"):
		return
	# Import pre-selector profiles, including wildcard names and ANT+ numbers.
	var meter: String = data.get("power", "sim")
	var hr: String = data.get("hr", "sim")
	if meter == "gr7" or data.get("gr7", false):
		devices.gr7 = spec_for("ble", ["gr7"], data.get("gr7_id", ""), "Horizon GR7")
		sources.resistance = "gr7"
	if meter != "sim":
		if meter != "gr7":
			var wanted: String = data.get("meters", {}).get(meter, "")
			if meter == "assioma" and wanted.is_empty():
				wanted = "Assioma"
			devices.power = spec_for("ant" if meter == "ant" else "ble", ["power"], wanted, "Power meter " + wanted)
		sources.power = "gr7" if meter == "gr7" else "power"
		sources.cadence = sources.power
	if hr in ["ble", "ant"]:
		devices.hr = spec_for(hr, ["hr"], data.get("hr_id", ""), "Heart monitor")
		sources.hr = "hr"
	else:
		sources.hr = hr


func assign(metric: String, key: String) -> void:
	if key == sources[metric]:
		return
	if metric == "power":
		set_erg(0)
		_erg_session = ""
	sources[metric] = key
	_seen[metric] = -INF
	_update_values(0.0)


func remove_device(key: String) -> void:
	devices.erase(key)
	readings.erase(key)
	status.erase(key)
	for metric in sources:
		if sources[metric] == key:
			assign(metric, "off")
	connect_devices()


func scan() -> void:
	_scan += 1
	_pending = true
	connect_devices()


func _radio(type: String) -> Dictionary:
	var result := {}
	for key in devices:
		if devices[key].radio == type:
			result[key] = devices[key]
	return result


func connect_devices() -> void:
	_again_at = INF
	var ant := _radio("ant")
	if devices.is_empty() and not _pending:
		stop()
		return
	if _pid > 0 and ant == _ant and OS.is_process_running(_pid):
		return
	var pending := _pending
	stop()
	_pending = pending
	_ant = ant
	if _udp.bind(0, "127.0.0.1") != OK:
		_fail("Cannot open sensor port")
		return
	_started = _now()
	_last_heard = _started
	_heard = false
	var args := ["run", "--script", bridge(),
		"--port", str(_udp.get_local_port()), "--managed", JSON.stringify(ant)]
	_pid = OS.create_process("uv", args)
	if _pid <= 0:
		_fail("Could not start the bridge. Check uv.")


## Where the program for the sensors is. The installed game takes it out of its package first, as uv can only run a file.
static func bridge() -> String:
	var path := ProjectSettings.globalize_path("res://bridge/sensor_bridge.py")
	if path.begins_with("/") and FileAccess.file_exists(path): return path
	DirAccess.make_dir_recursive_absolute("user://bridge")
	var f := FileAccess.open("user://bridge/sensor_bridge.py", FileAccess.WRITE)
	if f: f.store_buffer(FileAccess.get_file_as_bytes("res://bridge/sensor_bridge.py"))
	return ProjectSettings.globalize_path("user://bridge/sensor_bridge.py")


func set_erg(watts: int) -> void:
	erg_target = watts
	_erg_request = {}
	_erg_status = ""
	if power_source == "sim":
		_update_values(0.0)
	elif watts > 0 and not _erg_session.is_empty():
		_erg_request = {"sensor": power_source, "session": _erg_session, "watts": watts}
		_erg_status = "Connecting"
	if _udp.is_bound() and _heard:
		_send_control()


func erg_mode() -> String:
	if power_source == "sim":
		return "Sim ERG"
	return "Manual target" if _erg_status.is_empty() else _erg_status


func _send_control() -> void:
	var request := {"ble": _radio("ble"), "scan": _scan if _pending else 0, "erg": _erg_request}
	_udp.put_packet(JSON.stringify(request).to_utf8_buffer())


func stop() -> void:
	_erg_request = {}
	_erg_session = ""
	_erg_status = ""
	erg_target = 0
	if _udp.is_bound() and _heard:
		_udp.put_packet('{"stop":true}'.to_utf8_buffer())
	_udp.close()
	_pid = -1
	_again_at = INF
	_pending = false
	status.clear()
	readings.clear()
	bike_id = ""
	for k in _seen:
		_seen[k] = -INF


func _exit_tree() -> void:
	stop()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _fail(text: String) -> void:
	for key in devices:
		status[key] = text
	if _pending:
		_pending = false
		scan_complete.emit([], text)


## The bridge is gone. It comes back by itself: the first time soon, then with longer and longer pauses.
func _lose(why: String) -> void:
	_pid = -1
	_fail(why)
	if _heard and _now() - _started > 60.0: _pause = 3.0
	_again_at = _now() + _pause
	_pause = minf(_pause * 2.0, 60.0)


func _process(dt: float) -> void:
	_receive()
	if _now() > _again_at: connect_devices()
	_update_values(dt)


func _update_values(dt: float) -> void:
	for metric in sources:
		var record: Dictionary = readings.get(sources[metric], {})
		_seen[metric] = record.get(metric + "_at", -INF)
	power = (float(erg_target) if erg_target > 0 else sim_power) if sources.power == "sim" else value(sources.power, "power")
	cadence = value(sources.cadence, "cadence")
	if sources.cadence == "sim":
		cadence = 0.0 if power < 1.0 else clampf(62.0 + power * 0.1, 60.0, 105.0)
	resistance = int(value(sources.resistance, "resistance"))
	bike_id = readings.get(sources.resistance, {}).get("bike_id", "")
	if sources.hr == "sim":
		_sim_heart = lerpf(_sim_heart, clampf(85.0 + power * 0.32, 85.0, 188.0), 1.0 - exp(-dt / 25.0))
		heart = _sim_heart
	else:
		heart = value(sources.hr, "hr")


func _receive() -> void:
	if not _udp.is_bound():
		return
	while _udp.get_available_packet_count() > 0:
		var packet := JSON.new()
		if packet.parse(_udp.get_packet().get_string_from_utf8()) != OK or not packet.data is Dictionary:
			continue
		var message: Dictionary = packet.data
		_heard = true
		_last_heard = _now()
		if message.has("alive"):
			_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
			_send_control()
		elif message.has("scan") and message.scan == _scan and _pending:
			_pending = false
			scan_complete.emit(message.found, message.get("error", ""))
		else:
			_record(message)
	if _pid > 0 and not OS.is_process_running(_pid):
		_lose("Sensor bridge stopped" if _heard else "Could not start the bridge. Check uv.")
	elif _pid > 0 and _heard and _now() - _last_heard > SILENT:
		var asked := _pending
		stop()                              # it hangs, and ends itself when it hears no more from here
		_pending = asked                    # whoever waits for the end of a search is told
		_lose("Sensor bridge stopped")
	elif _pid > 0 and not _heard and _now() - _started > 4.0:
		for key in devices:
			status[key] = "Preparing sensor software"


func _record(message: Dictionary) -> void:
	var key: String = message.get("sensor", "")
	if not devices.has(key):
		return
	if key == power_source and message.has("erg_session"):
		if _erg_session != message.erg_session:
			_erg_session = message.erg_session
			_erg_request = {}
			_erg_status = ""
		if not _erg_request.is_empty() and message.get("watts", 0) == erg_target:
			_erg_status = message.get("erg_status", "Manual target")
		return
	if message.has("status"):
		if key == power_source:
			_erg_session = ""
			_erg_request = {}
			_erg_status = ""
		status[key] = message.status
		return
	var record: Dictionary = readings.get(key, {})
	for metric in METRICS:
		if message.get(metric) is float and supports(devices[key], metric):
			record[metric] = message[metric]
			record[metric + "_at"] = _now()
	if message.has("bike_id"):
		record.bike_id = message.bike_id
	readings[key] = record


func value(key: String, metric: String) -> float:
	var record: Dictionary = readings.get(key, {})
	return record.get(metric, 0.0) if _now() - record.get(metric + "_at", -INF) < HOLD else 0.0


func is_lost(metric: String) -> bool:
	return sources[metric] != "sim" and _now() - _seen[metric] >= HOLD


func fresh_for_calibration() -> bool:
	var cutoff := _now() - 1.5
	var meter: Dictionary = devices.get(sources.power, {})
	return "power" in meter.get("kinds", []) and "gr7" not in meter.get("kinds", []) \
			and devices.has(sources.cadence) and _seen.power >= cutoff and _seen.cadence >= cutoff and _seen.resistance >= cutoff

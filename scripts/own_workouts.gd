class_name OwnWorkouts extends RefCounted
## Workouts that the rider has made or brought along: .zwo files in user://workouts, the format that most training programs can write.

const PREFIX := "own:"             # + file name without its ending
const FOLDER := "user://workouts"

static var _known := {}            # id -> entry as in Workout.LIST


static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for f in DirAccess.get_files_at(FOLDER): if f.get_extension().to_lower() == "zwo": out.append(PREFIX + f.get_basename())
	return out


static func file_of(id: String) -> String:
	return "%s/%s.zwo" % [FOLDER, id.trim_prefix(PREFIX)]


static func entry(id: String) -> Array:
	if not _known.has(id): _known[id] = read(file_of(id))
	return _known[id]


## Reads a file; [] if there is no workout in it.
static func read(path: String) -> Array:
	var xml := XMLParser.new()
	if xml.open(path) != OK: return []
	var name := path.get_file().get_basename()
	var text := ""
	var steps := []
	var tag := ""
	var inside := false
	while xml.read() == OK:
		match xml.get_node_type():
			XMLParser.NODE_ELEMENT:
				tag = xml.get_node_name().to_lower()
				if tag == "workout": inside = not xml.is_empty()
				elif inside: _take(steps, tag, xml)
			XMLParser.NODE_TEXT:
				var t := xml.get_node_data().strip_edges().replace("\n", " ")
				if t != "" and tag == "name": name = t.left(40)
				elif t != "" and tag == "description": text = t.left(160)
			XMLParser.NODE_ELEMENT_END:
				if xml.get_node_name().to_lower() == "workout": inside = false
				tag = ""
	var sum := 0.0
	for s: Array in steps:
		if s[0] is int: for one: Array in s.slice(1): sum += one[1] * s[0]
		else: sum += s[1]
	if sum < 30.0 or sum > 8 * 3600.0 or steps.size() > 400: return []
	return ["%s · %d min" % [name.replace(" · ", " "), roundi(sum / 60.0)], text if text != "" else "Your own workout", steps]


static func _take(steps: Array, tag: String, xml: XMLParser) -> void:
	var num := func(key: String, other: float) -> float:
		for i in xml.get_attribute_count():
			if xml.get_attribute_name(i).to_lower() == key and xml.get_attribute_value(i).is_valid_float(): return xml.get_attribute_value(i).to_float()
		return other
	var share := func(key: String, other: float) -> float: return clampf(num.call(key, other), 0.2, 2.5)
	var secs: float = clampf(num.call("duration", 0.0), 0.0, 4.0 * 3600.0)
	var rpm := func(key: String) -> Dictionary:
		var c: float = num.call(key, 0.0)
		return {rpm = [int(c) - 5, int(c) + 5]} if c >= 40.0 and c <= 150.0 else {}
	match tag:
		"warmup", "cooldown", "ramp":
			var a: float = share.call("powerlow", 0.5)
			var b: float = share.call("powerhigh", 0.7)
			if secs >= 1.0: steps.append([{"warmup": "Warm up", "cooldown": "Cool down", "ramp": "Ramp"}[tag], secs, a, b, rpm.call("cadence")])
		"steadystate":
			var p: float = share.call("power", share.call("powerlow", 0.65))
			if secs >= 1.0: steps.append(["Hard" if p >= 1.0 else "Tempo" if p >= 0.85 else "Steady" if p >= 0.62 else "Easy", secs, p, p, rpm.call("cadence")])
		"freeride", "maxeffort":
			if secs >= 1.0: steps.append(["As you like" if tag == "freeride" else "All you have", secs, 0.0, 0.0, {}])
		"intervalst":
			var on: float = clampf(num.call("onduration", 0.0), 0.0, 7200.0)
			var off: float = clampf(num.call("offduration", 0.0), 0.0, 7200.0)
			var p: float = share.call("onpower", share.call("poweronhigh", 1.0))
			var q: float = share.call("offpower", share.call("poweroffhigh", 0.5))
			var n := clampi(int(num.call("repeat", 1.0)), 1, 60)
			if on >= 1.0 and off >= 1.0: steps.append([n, ["Hard" if p >= 0.95 else "Tempo", on, p, p, rpm.call("cadence")], ["Easy", off, q, q, rpm.call("cadenceresting")]])
			elif on >= 1.0: steps.append(["Hard", on * n, p, p, rpm.call("cadence")])


## Copies a file into the folder. Returns its id, or "" if it is no workout.
static func bring(path: String) -> String:
	if read(path).is_empty(): return ""
	var id := PREFIX + clean(path.get_file().get_basename())
	DirAccess.make_dir_recursive_absolute(FOLDER)
	if ProjectSettings.globalize_path(file_of(id)) != ProjectSettings.globalize_path(path) and DirAccess.copy_absolute(path, file_of(id)) != OK: return ""
	_known.erase(id)
	return id


## Writes rows of the editor: [name, seconds, from, to, extras] or [times, hard one, easy one]. Returns the id.
static func write(name: String, steps: Array) -> String:
	var id := PREFIX + clean(name)
	var out := "<workout_file>\n  <name>%s</name>\n  <sportType>bike</sportType>\n  <workout>\n" % name.xml_escape()
	for s: Array in steps:
		if s[0] is int:
			out += '    <IntervalsT Repeat="%d" OnDuration="%d" OffDuration="%d" OnPower="%.3f" OffPower="%.3f"%s%s/>\n' % [s[0], s[1][1], s[2][1], s[1][2], s[2][2], _rpm(s[1], "Cadence"), _rpm(s[2], "CadenceResting")]
		elif s[2] <= 0.0: out += '    <FreeRide Duration="%d"/>\n' % s[1]
		elif is_equal_approx(s[2], s[3]): out += '    <SteadyState Duration="%d" Power="%.3f"%s/>\n' % [s[1], s[2], _rpm(s, "Cadence")]
		else: out += '    <%s Duration="%d" PowerLow="%.3f" PowerHigh="%.3f"%s/>\n' % ["Warmup" if s[0] == "Warm up" else "Cooldown" if s[0] == "Cool down" else "Ramp", s[1], s[2], s[3], _rpm(s, "Cadence")]
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var f := FileAccess.open(file_of(id), FileAccess.WRITE)
	if f == null: return ""
	f.store_string(out + "  </workout>\n</workout_file>\n")
	f.close()
	_known.erase(id)
	return id


static func _rpm(s: Array, key: String) -> String:
	return ' %s="%d"' % [key, (s[4].rpm[0] + s[4].rpm[1]) / 2] if s.size() > 4 and s[4].has("rpm") else ""


static func clean(name: String) -> String:
	var out := name.strip_edges().validate_filename().replace(":", " ").left(40).strip_edges()
	return out if out != "" and not out.begins_with(".") else "Workout"

class_name Keep extends RefCounted
## Writes the files of a rider so that a crash, a power cut or a full disk never costs what was there before: first a new file beside the
## old one, then the names change. The version before stays as .bak and is read when the file itself is damaged.

static var trouble := ""             # the file that could not be written last, "" once writing works again


## A value from a settings file, or the usual one if it is missing or of another kind.
static func value(c: ConfigFile, section: String, key: String, usual: Variant) -> Variant:
	return fit(c.get_value(section, key, usual), usual)


static func fit(v: Variant, usual: Variant) -> Variant:
	var a := typeof(v)
	var b := typeof(usual)
	if a == b: return usual if v is float and not is_finite(v) else v
	if a == TYPE_INT and b == TYPE_FLOAT or a == TYPE_STRING_NAME and b == TYPE_STRING: return type_convert(v, b)
	if a == TYPE_FLOAT and b == TYPE_INT and is_finite(v): return int(v)
	return usual


## True if every byte has arrived.
static func store(path: String, bytes: PackedByteArray) -> bool:
	trouble = path
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var fresh := path + ".new"
	if not fill(fresh, bytes):
		if FileAccess.file_exists(fresh): DirAccess.remove_absolute(fresh)
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"): DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(fresh, path) != OK: return false
	trouble = ""
	return true


## Writes and looks whether it is all there: a full disk is only noticed afterwards.
static func fill(path: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(bytes)
	f.close()
	f = FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() == bytes.size()


## A settings file; when it is damaged the version before, and the damaged one is put aside.
static func config(path: String) -> ConfigFile:
	for p: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var c := ConfigFile.new()
		if c.load(p) == OK and not c.get_sections().is_empty(): return c
		if p == path: DirAccess.copy_absolute(path, path + ".damaged")
	return ConfigFile.new()


## Puts the present version aside, if it can be read, before something else writes the file.
static func back_up(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f and f.get_length() >= 8 and f.get_32() == f.get_length() - 4: DirAccess.copy_absolute(path, path + ".bak")


static func store_config(c: ConfigFile, path: String) -> bool:
	return store(path, c.encode_to_text().to_utf8_buffer())


## A stored Dictionary, {} if there is none.
static func data(path: String) -> Dictionary:
	for p: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f and f.get_length() >= 8 and f.get_32() <= f.get_length() - 4:       # get_var complains loudly about anything else
			f.seek(0)
			var got: Variant = f.get_var()
			if got is Dictionary: return got
		if p == path: DirAccess.copy_absolute(path, path + ".damaged")
	return {}


static func store_data(path: String, what: Dictionary) -> bool:
	var body := var_to_bytes(what)
	var all := PackedByteArray()
	all.resize(4)
	all.encode_u32(0, body.size())          # as FileAccess.store_var writes it
	all.append_array(body)
	return store(path, all)

class_name Keep extends RefCounted
## Writes the files of a rider so that a crash, a power cut or a full disk never costs what was there before: first a new file beside the
## old one, then the names change. The version before stays as .bak and is read when the file itself is damaged.

static var trouble := ""             # the file that could not be written last, "" once writing works again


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

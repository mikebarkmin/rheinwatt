class_name Riders extends RefCounted
## Whose files are whose. Everything a rider leaves behind is kept under their key: the name they began with. It stays when they are renamed.

const SECTIONS := ["user://rivals.cfg", "user://stretches.cfg", "user://plan.cfg", "user://daily.cfg"]


static func key(p: Dictionary) -> String:
	return p.key if p.get("key") is String and p.key != "" else str(p.get("name", ""))


## A key for a new rider that nobody else has, for somebody may have been called that before.
static func new_key(name: String, all: Array) -> String:
	var out := name
	var n := 2
	while all.any(func(p: Dictionary) -> bool: return key(p).nocasecmp_to(out) == 0):
		out = "%s %d" % [name, n]
		n += 1
	return out


## Takes away what the game knows of a rider: logbook and map into the bin, the rest is erased. The recorded rides stay.
static func forget(who: String) -> void:
	for file: String in [Logbook.file_of(who), Explorer.file_of(who)]:
		for f: String in [file, file + ".bak"]: throw_away(f)
	if DirAccess.dir_exists_absolute(Ghost.FOLDER):
		for f in DirAccess.get_files_at(Ghost.FOLDER):
			if Keep.data(Ghost.FOLDER + "/" + f).get("rider") == who: throw_away(Ghost.FOLDER + "/" + f)
	for file: String in SECTIONS:
		if not FileAccess.file_exists(file): continue
		var c := Keep.config(file)
		if c.has_section(who):
			c.erase_section(who)
			if c.get_sections().is_empty(): c.set_value("game", "version", 1)      # an empty file would count as a damaged one
			Keep.store_config(c, file)


## Into the bin of the computer. False if it is still there.
static func throw_away(file: String) -> bool:
	if not FileAccess.file_exists(file): return true
	return OS.move_to_trash(ProjectSettings.globalize_path(file)) == OK

extends SceneTree
## Looks into the packed game: is everything in it that it reads by itself, and nothing private? Used by tools/install_app.sh:
##   godot --headless --main-pack cycloride.pck -s tools/check_app.gd

const NEEDS := ["bridge/sensor_bridge.py", "bridge/99-ant-usb.rules", "city/map/tours.json", "music/rock.kit", "music/rock.notes", "music/rock.json", "music/LICENSE.md", "voice/de.voice", "voice/en.voice", "voice/host_de.voice", "routes/oberkassel.gpx"]
const NEVER := ["my_rides", "polar-user", "review", "reference", "komoot", "tests/", "art/", "scan.jsonl", ".codex", "scratch"]


func _init() -> void:
	var files := PackedStringArray()
	_walk("res://", files)
	var wrong := []
	for f: String in NEEDS: if not FileAccess.file_exists("res://" + f): wrong.append("missing: " + f)
	for f in files:
		for n: String in NEVER: if n in f.to_lower(): wrong.append("must not be in it: " + f)
		if f.get_extension() == "gpx" and not f.begins_with("res://routes/"): wrong.append("a route that is not part of the game: " + f)
	var script := Sensors.bridge()
	if script.begins_with("res://") or not FileAccess.file_exists(script): wrong.append("the program for the sensors does not come out of the package: " + script)
	for w: String in wrong: printerr("FAIL ", w)
	if wrong.is_empty(): print("ok    %d files, nothing missing, nothing private, sensors: %s" % [files.size(), script])
	quit(mini(wrong.size(), 1))


func _walk(folder: String, files: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(folder): files.append(folder.path_join(f))
	for d in DirAccess.get_directories_at(folder): _walk(folder.path_join(d), files)

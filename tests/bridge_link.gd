extends SceneTree
## Starts the real bridge (needs uv), checks that it reports in and that it quits
## after the game stops listening.  godot --headless --path . -s tests/bridge_link.gd
func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var s = load("res://scripts/sensors.gd").new()
	root.add_child(s)
	s.load_profile({"power": "ble", "hr": "ant"})
	s.connect_devices()
	var pid: int = s._pid
	await create_timer(7.0).timeout    # longer than the bridge's own timeout
	var up: bool = s._heard and OS.is_process_running(pid)
	print("status: ", s.status)
	s.stop()
	await create_timer(8.0).timeout
	var gone := not OS.is_process_running(pid)
	print("%s bridge runs while the game listens\n%s bridge quits after the game" % ["ok   " if up else "FAIL ", "ok   " if gone else "FAIL "])
	quit(0 if up and gone else 1)

extends SceneTree
## Fly mode: godot --headless --path . -s tests/fly.gd
var failed := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if Streets.shared() == null:
		print("OK (no city map installed)")
		quit()
		return
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.load_roam("Luegallee")
	main.start_ride()
	main.engine.distance = 120.0
	await process_frame
	main.toggle_fly()
	await process_frame
	var fly: Fly = main.fly
	var left_at: float = main.engine.distance
	check(main.state == main.State.FLY and not main.ui.visible, "takes off from a ride")
	var there := "51.263100, 6.734500, 90.0, 135, -30"
	check(fly.go_to(there) and fly.code() == there, "a copied position gives the same view (%s)" % fly.code())
	check(not fly.go_to("Nowhere Street 99"), "an unknown place is refused")
	for i in 3000:
		await process_frame
		if i > 20 and main.world.jobs.is_empty() and fly.jobs.is_empty() and main.world.town.is_idle(): break
	var p := Vector2(fly.pos.x, fly.pos.z)
	check(main.world.chunks.has(Vector2i((p / ChunkBuilder.SIZE).floor())), "the land there is loaded (%d pieces)" % main.world.chunks.size())
	check(main.cam.position.distance_to(Vector3(p.x - main.route.origin.x, 90.0, p.y - main.route.origin.y)) < 0.01, "the camera is at that place")
	check(fly.tiles.size() == 49, "%d tiles of coloured streets" % fly.tiles.size())
	# colours against the network itself
	var tile := Vector2i((p / Fly.TILE).floor())
	var c: PackedColorArray = fly.tiles[tile].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var seen := [0, 0]
	for col in c:
		if col.g > 0.7: seen[0] += 1
		elif col.b < 0.5: seen[1] += 1
	var want := [0, 0]
	var net := Streets.shared()
	var box := Rect2(Vector2(tile) * Fly.TILE, Vector2.ONE * Fly.TILE)
	for n in net.nodes.size() / 3:
		if box.has_point(net.flat(n)):
			var many := fly.neighbours(n).size()
			if many > 2: want[0] += 1
			elif many == 1: want[1] += 1
	check(want[0] > 5 and seen[0] == want[0] * 36 and seen[1] == want[1] * 36, "%d junctions and %d dead ends coloured, as in the network" % want)
	# faults: mark one, find it in the list again
	var dir := "user://review_test/"
	DirAccess.make_dir_recursive_absolute(dir)
	for old in ["marks.jsonl", "findings.json"]:
		DirAccess.remove_absolute(dir + old)
	var spot := fly.code()
	var photo := Image.create_empty(4, 3, false, Image.FORMAT_RGBA8)
	photo.fill(Color.RED)
	fly._attach(photo)
	check(fly.marking and fly.goto.visible and fly.attachment.visible, "pasting an image starts a mark")
	fly.goto.text = "wall in the street"
	fly._attach(photo)
	check(fly.goto.text == "wall in the street", "replacing a reference keeps the note")
	fly.mark(fly.goto.text, dir)
	fly._close_goto()
	fly._attach(photo)
	fly._close_goto()
	fly.mark("", dir)
	var rows := FileAccess.get_file_as_string(dir + "marks.jsonl").strip_edges().split("\n")
	var noted: Dictionary = JSON.parse_string(rows[0])
	check(rows.size() == 2 and noted.view == spot and noted.text == "wall in the street", "a marked fault is noted with its view")
	var saved := Image.load_from_file(dir + noted.reference)
	check(saved != null and saved.get_size() == photo.get_size() and saved.get_data() == photo.get_data(), "reference is saved losslessly with the mark")
	check(not JSON.parse_string(rows[1]).has("reference"), "cancelled reference stays out of the next mark")
	noted.merge({id = 7, status = "open", by = "user", severity = 3})
	FileAccess.open(dir + "findings.json", FileAccess.WRITE).store_string(JSON.stringify({next = 9, items = {"7" = noted, "8" = {id = 8, status = "closed", by = "scan", severity = 3, view = there, text = ""}}}))
	fly.go_to("51.2, 6.8, 100, 0, 0")
	check(fly.next_fault(dir).begins_with("#7 (1 open)") and fly.code() == spot, "N flies to the next open fault")
	# the cross
	var s: int = net.nearest(p, 200.0, Vector2.ZERO, true)[0]
	var mid := (net.node(net.sa[s]) + net.node(net.sb[s])) / 2.0
	fly.pos = mid + Vector3(0, 30, 0)
	fly.pitch = -1.55
	fly._aim()
	check(fly.target.get("seg", -1) >= 0 and fly.target.at.distance_to(mid) < 6.0, "the cross names the street below")
	main.toggle_fly()
	await process_frame
	check(main.state == main.State.PAUSE and main.ui.visible and main.world.focus == null and fly.tiles.is_empty(), "comes back to the paused ride")
	var here: Vector3 = main.route.at(main.shown_distance)
	var k := Vector2i(((main.route.origin + Vector2(here.x, here.z)) / ChunkBuilder.SIZE).floor())
	check(main.world.chunks.has(k) and Vector2(here.x, here.z).length() < 1600.0 and main.engine.distance == left_at, "the land around the rider is back, the ride has not moved")
	main.to_menu()
	main.toggle_fly()
	main.toggle_fly()
	check(main.state == main.State.MENU, "and from the menu to the menu")
	main.queue_free()
	await process_frame
	print("OK" if failed == 0 else "%d FAILED" % failed)
	quit(1 if failed else 0)

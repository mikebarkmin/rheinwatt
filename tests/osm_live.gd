extends SceneTree
## Downloads the map along a route and reports what came back. Needs the internet, so tests/all.sh leaves it out.
##   godot --headless --path . -s tests/osm_live.gd -- ROUTE.gpx
func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var r := Route.new()
	var problem := r.load_gpx(OS.get_cmdline_user_args()[0])
	if problem != "":
		print("FAIL  ", problem)
		quit(1)
		return
	var source := OsmSource.new()
	root.add_child(source)
	var got := []
	source.land_ready.connect(func(l): got.append(l))
	source.start(r)
	var t := Time.get_ticks_msec()
	var said := ""
	while Time.get_ticks_msec() - t < 110000:
		source.update(0.0, root.get_process_delta_time())
		if source.status != said:
			said = source.status
			print("%5.1f s  %s" % [(Time.get_ticks_msec() - t) / 1000.0, said])
		if got.size() == mini(2, ceili((r.pts.size() - 1) / float(OsmSource.STRETCH))):
			break
		await process_frame
	var lands: Array[OsmLand] = []
	for l: OsmLand in got:
		lands.append(l)
		var n := {}
		for c in l.cells.values():
			for k in c: n[k] = n.get(k, 0) + c[k].size()
		print("stretch %d-%d: %s, %d chunks, names %s" % [l.first, l.last, n, l.cells.size(), Array(l.names).reduce(func(a, x): return a if x == "" or x in a else a + [x], [])])
	var b := ChunkBuilder.new(r, true, lands)
	var worst := 0.0
	var total := 0.0
	var keys := {}
	for i in range(0, r.pts.size(), 24): keys[Vector2i((r.pts[i] / ChunkBuilder.SIZE).floor())] = true
	for k in keys:
		var t0 := Time.get_ticks_usec()
		b.build(k)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		worst = maxf(worst, ms)
		total += ms
	print("%s %d of the stretches, %d chunks at the road: %.0f ms each, worst %.0f ms" % ["ok   " if not got.is_empty() else "FAIL ", got.size(), keys.size(), total / keys.size(), worst])
	source.queue_free()
	await process_frame
	quit(0 if not got.is_empty() else 1)

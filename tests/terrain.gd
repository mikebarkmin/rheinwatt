extends SceneTree
## Checks that the land never covers the road and never drops far below it.
##   godot --headless --path . -s tests/terrain.gd -- ROUTE.gpx [...] [roam:START ...]
## Add --full after -- to check entire GPX tracks and their offline city scenery where available.
func _init() -> void:
	var full := "--full" in OS.get_cmdline_user_args()
	var bad := 0
	var jobs := []                       # [path, with the real ground of the city]
	for path in OS.get_cmdline_user_args():
		if path == "--full":
			continue
		if not path.begins_with("roam:"):
			jobs.append([path, false])
		if path.begins_with("roam:") or full or "oberkassel" in path:
			jobs.append([path, true])
	for job in jobs:
		var path: String = job[0]
		var r := Route.new()
		var t := Time.get_ticks_msec()
		var problem := ""
		if path.begins_with("roam:"):          # free roam: 6 km from there, turning at random
			seed(7)
			var net := Streets.shared()
			var where: int = net.find(path.trim_prefix("roam:"))
			if where < 0:
				print("FAIL  no such place: ", path)
				bad += 1
				continue
			r = Roam.new(net, where, net.found)
		else:
			problem = r.load_gpx(path)
		if problem != "":
			print("FAIL  ", problem)
			bad += 1
			continue
		if job[1] and not r.in_city:
			continue
		var loaded := Time.get_ticks_msec() - t
		var b := ChunkBuilder.new(r, job[1])
		var chunks := {}
		var built := {}
		var blocked := 0
		var build_ms := 0.0
		var stop := 6000.0 if r is Roam else (r.length if full else minf(r.length, 6000.0))
		var built_count := 0
		var asked := -1.0
		var covered := 0
		var count := 0
		var worst := -INF
		var gap := 0.0
		var d := 0.0
		while d < stop:
			if r is Roam:
				r.plan(d)
				var j: Dictionary = r.next_junction(d)
				if not j.is_empty() and j.arc != asked:
					asked = j.arc
					r.steer(d, randi_range(-2, 2))
			var edge: float = r.half_at(d)
			for lane in [-edge + 0.1, 0.0, edge - 0.1]:
				var p3 := r.at(d, lane)
				var p := Vector2(p3.x, p3.z)
				var key := Vector2i((p / ChunkBuilder.SIZE).floor())
				if not chunks.has(key):
					if full and built.size() >= 32:
						built.clear()
						chunks.clear()
					built_count += 1
					var t0 := Time.get_ticks_usec()
					built[key] = b.build(key)
					chunks[key] = built[key].verts
					build_ms += (Time.get_ticks_usec() - t0) / 1000.0
				var q := (p - Vector2(key) * ChunkBuilder.SIZE) / ChunkBuilder.Q
				var i := clampi(int(q.x), 0, ChunkBuilder.N - 1)
				var j := clampi(int(q.y), 0, ChunkBuilder.N - 1)
				var u := q.x - i
				var v := q.y - j
				var k := j * (ChunkBuilder.N + 1) + i
				var h00: float = chunks[key][k].y
				var h10: float = chunks[key][k + 1].y
				var h01: float = chunks[key][k + ChunkBuilder.N + 1].y
				var h11: float = chunks[key][k + ChunkBuilder.N + 2].y
				var h := h00 + u * (h10 - h00) + v * (h11 - h10) if u > v else h00 + v * (h01 - h00) + u * (h11 - h01)
				count += 1
				var on_bridge: bool = job[1] and r.track.bridge[int(d / Route.STEP)] == 1
				if on_bridge or (full and job[1] and lane == 0.0):
					# anything of the bridge that stands in the lane at chest height, such as a parapet
					var deck: PackedVector3Array = built[key].decks.v
					for m in range(0, deck.size(), 3):
						var mid3 := (deck[m] + deck[m + 1] + deck[m + 2]) / 3.0 + Vector3(key.x, 0, key.y) * ChunkBuilder.SIZE
						if absf(mid3.x - p3.x) < 9.0 and absf(mid3.z - p3.z) < 9.0 and lane == 0.0:
							var a2 := deck[m] + Vector3(key.x, 0, key.y) * ChunkBuilder.SIZE
							var on: Variant = Geometry3D.segment_intersects_triangle(r.at(d, r.line_at(d) - 0.6) + Vector3.UP * 0.77, r.at(d, r.line_at(d) + 0.6) + Vector3.UP * 0.77,
								a2, a2 + deck[m + 1] - deck[m], a2 + deck[m + 2] - deck[m])
							if on != null:
								blocked += 1
								if OS.get_environment("WHERE") != "": print("  %.0f m: something at %s, over %s" % [d, r.lat_lon(d), r.track.names[int(d / Route.STEP)]])
								break
				if on_bridge:
					continue                 # the ground is far below, the bridge deck is separate
				if h > p3.y:
					covered += 1
					if OS.get_environment("WHERE") != "": print("  %.0f m lane %.1f: %.2f m over road at %.2f, %s" % [d, lane, h - p3.y, p3.y, r.lat_lon(d)])
				worst = maxf(worst, h - p3.y)
				gap = minf(gap, h - p3.y)
			d += 3.0
		var ok := covered == 0 and blocked == 0
		if blocked > 0: print("  %d places with something standing in the lane on a bridge" % blocked)
		if not ok: bad += 1
		print("%s %s%s, %.1f km, %d m up, loaded in %d ms, %.0f ms per chunk: %d of %d road points covered (highest %+.2f m, lowest %+.2f m) %s" % [
			"ok   " if ok else "FAIL ", path.get_file(), " in the city" if job[1] else "", r.length / 1000, r.ascent, loaded, build_ms / built_count, covered, count, worst, gap, r.warning])
	quit(1 if bad else 0)

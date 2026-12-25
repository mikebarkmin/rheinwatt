extends SceneTree
## Free roam on the real street network: random turns must never break the line. Skips without the city map.
var bad := 0


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: bad += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var t := Time.get_ticks_msec()
	var net := Streets.shared()
	if net == null:
		print("ok    no city map installed, skipped")
		quit()
		return
	print("ok    network loaded in %d ms" % (Time.get_ticks_msec() - t))
	ok("places are found by name, district and link", net.find("Luegallee") >= 0 and net.name_of(net.nearest(net.flat(net.find("luegallee")), 3.0)[0]) != "" and net.find("Kaiserswerth") >= 0
		and net.find("https://www.openstreetmap.org/#map=15/51.23830/6.73224") >= 0 and net.find("Nirgendwostraße 7") < 0 and net.find("48.1, 11.5") < 0)
	ok("districts", net.place(Streets.project(51.2383, 6.7322)) == ["Heerdt", "Düsseldorf"] and net.place(Streets.project(51.2520, 6.6990))[1] == "Meerbusch")
	var parks := ["Flingern", "Südpark", "Volksgarten", "Zoo", "Strandbad Lörick", "Schloss Kalkum", "Quirinus-Münster"].filter(func(n: String) -> bool: return net.find(n) < 0)
	ok("parks, lakes and castles are found, %s" % [parks], parks.is_empty() and net.flat(net.find("Volksgarten")).distance_to(Streets.project(51.2070, 6.7995)) < 400.0)
	ok("typing brings suggestions, and each of them is found", "Volksgarten" in net.suggest("volks", 6) and "Schlossturm" in net.suggest("schloss", 6) and net.suggest("x", 6).is_empty()
		and Array(net.suggest("rhein", 6)).all(func(n: String) -> bool: return net.find(n) >= 0))
	var astray := Streets.CENTRES.keys().filter(func(town: String) -> bool:
		var n := net.find(town)
		var street: String = Streets.CENTRES[town].get_slice(",", 0)
		return n < 0 or not Array(net.inside(Rect2(net.flat(n), Vector2.ZERO).grow(3.0))).any(func(s: int) -> bool: return net.name_of(s) == street))
	ok("districts start in their old centre %s" % [astray], astray.is_empty())
	var river := Roam.new(net, net.find("Am Hochofen"), "Am Hochofen")
	ok("Am Hochofen reaches the Rhine embankment", river.junctions.any(func(j: Dictionary) -> bool:
		return j.options.any(func(o): return o.name == "Rheinufer") and j.options.any(func(o): return o.name == "Werftstraße")))
	var street := "Düsseldorfer Straße"
	var turn := Roam.new(net, net.find(street + ", Meerbusch"), street)
	var approach := turn.at(100.0)
	ok("can turn back", turn.turn_back(100.0) == "")
	ok("only the current pass is paved", turn.road_span(110.0).y == turn.road_span(145.0).x and is_equal_approx(turn.road_span(110.0).y, 134.0))
	ok("turn retraces the approach through the junction", turn.at(168.0).distance_to(approach) < 1.0)
	# where the map ends the road is closed and the ride goes back the same way
	var ends := []
	for n in net.nodes.size() / 3:
		if net.edge_at(n) != Vector2.ZERO:
			ends.append(n)
	ok("%d streets are closed at the edge of the map" % ends.size(), ends.size() > 100 and ends.size() < 1000
		and ends.all(func(n: int) -> bool: return Streets.LAND.has_point(net.flat(n)) and not Streets.LAND.grow(-1500.0).has_point(net.flat(n))))
	var turned := 0
	var tried := 0
	for n: int in ends:
		var r := Roam.new(net, net.to[net.first[n]])
		r._cut(0)
		r._raw.clear()
		r.track.cut(0)
		r.junctions.clear()
		r._go(n, r._edge(r._node[0], n))
		var there := r._arc[-1]
		r.plan(0.0)
		tried += 1
		if not r.closed_at(there).is_empty() and r.closed_ahead(maxf(there - 5.0, 0.0)) < 6.0 and r._node[2] == r._node[0] and r.reversals[0] == there and net.is_dead_end(r._node[0], n):
			turned += 1
	ok("the ride turns round at %d of %d of them" % [turned, tried], turned == tried)
	var luegallee := net.find("Luegallee")
	ok("a main street is no dead end", not net.is_dead_end(luegallee, net.to[net.first[luegallee]]))
	var glide := Glide.new()
	var last_pos: Vector3 = glide.step(turn, 120.0).pos
	var continuous := true
	for m in range(1, 121):
		var way := glide.step(turn, 120.0 + m * 0.25)
		if last_pos.distance_to(way.pos) > 0.5 or not way.dir.is_finite() or way.dir.length() < 0.01:
			continuous = false
		last_pos = way.pos
	ok("bike turns smoothly across the existing road", continuous)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wrong := 0
	var jump := 0.0
	var junctions := 0
	var back := 0
	var moved := 0.0
	var worst := 0
	var total := 0.0
	var tight := 0
	for ride in 24:
		var start := net.start_near(Vector2(rng.randf_range(-6500, 6500), rng.randf_range(-5000, 5000)))
		if start < 0:
			continue
		var r := Roam.new(net, start)
		var state := rng.state
		var took := PackedInt64Array()
		var d := 0.0
		var last := -1.0
		while d < 6000.0:
			var here := r.at(d)
			var t0 := _busy()
			r.plan(d)
			var j := r.next_junction(d)
			if not j.is_empty() and j.arc != last and j.arc - d < 150.0:
				last = j.arc
				junctions += 1
				if j.options.size() < 2: wrong += 1
				r.steer(d, rng.randi_range(-2, 2))
			elif rng.randf() < 0.004 and r.turn_back(d) == "":
				back += 1
			took.append(_busy() - t0)
			moved = maxf(moved, here.distance_to(r.at(d)))    # the road under the wheels must stay
			if r.length < d + 500.0: wrong += 1
			var next := r.at(d + 4.0)
			jump = maxf(jump, here.distance_to(next))
			if here.distance_to(next) < 0.4: tight += 1
			d += 4.0
			total += 4.0
		for once_more in 2:                       # slow is only what is slow every time, not when the computer had other things to do
			if _most(took) >= 40000: took = _again(net, start, state, took)
		worst = maxi(worst, _most(took))
		if r.track.last != r.pts.size() - 1 or r.ele.size() != r.pts.size() or r.side.size() != r.pts.size(): wrong += 1
		for i in range(1, r._node.size()):        # only along streets, and never against a one-way street
			if r._node[i] >= 0 and r._node[i - 1] >= 0 and r._edge(r._node[i - 1], r._node[i]) < 0: wrong += 1
		for i in r.pts.size():
			if not r.pts[i].is_finite() or not r.side[i].is_normalized(): wrong += 1
	ok("%.0f km with %d junctions and %d turns, %d faults" % [total / 1000.0, junctions, back, wrong], wrong == 0 and junctions > 200 and back > 10)
	ok("the road under the rider never moves (%.3f m), no gaps (%.2f m)" % [moved, jump], moved < 0.01 and jump < 6.0)
	ok("planning takes at most %.1f ms" % (worst / 1000.0), worst < 40000)
	print("SOMETHING FAILED" if bad else "all good")
	quit(1 if bad else 0)


static func _most(took: PackedInt64Array) -> int:
	var most := 0
	for t in took: most = maxi(most, t)
	return most


## The same ride with the same decisions once more: the shorter time of each step.
static func _again(net: Streets, start: int, state: int, took: PackedInt64Array) -> PackedInt64Array:
	var rng := RandomNumberGenerator.new()
	rng.state = state
	var r := Roam.new(net, start)
	var last := -1.0
	for i in took.size():
		var d := i * 4.0
		var t0 := _busy()
		r.plan(d)
		var j := r.next_junction(d)
		if not j.is_empty() and j.arc != last and j.arc - d < 150.0:
			last = j.arc
			r.steer(d, rng.randi_range(-2, 2))
		elif rng.randf() < 0.004: r.turn_back(d)
		took[i] = mini(took[i], _busy() - t0)
	return took


## Microseconds of work so far. What other programs take meanwhile does not count, where the system tells.
static func _busy() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	var spent := f.get_line().get_slice(" ", 0).to_int() / 1000 if f else 0
	return spent if spent > 0 else Time.get_ticks_usec()

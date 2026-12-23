extends SceneTree
## Checks the offline city pack: ground, houses, which way faces look, speed and use from threads.
## `-- DIR` checks another pack. Without a pack there is nothing to check and it says so.
var bad := 0


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: bad += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0] if args.size() > 0 else "res://city/duesseldorf"
	var start := Time.get_ticks_usec()
	var city := City.open(dir)
	if city == null:
		print("ok    SKIPPED: no city pack in %s, build it with tools/build_city.py" % dir)
		quit()
		return
	print("      opened in %.1f ms, %d tiles" % [(Time.get_ticks_usec() - start) / 1000.0, city._there.size()])
	ok("a missing pack is null", City.open("res://city/nowhere") == null)
	var full := city._there.size() > 200
	var home := City.place(51.238, 6.732)          # Oberkassel
	ok("covers Oberkassel, not Cologne", city.covers(home) and not city.covers(City.place(50.94, 6.96)))
	if not city._gardens.is_empty():
		var total := 0
		var valid := true
		for key: Vector2i in city._gardens:
			var data := city.gardens(key)
			if data.size() % 3 != 0:
				valid = false
				break
			for i in range(0, data.size(), 3):
				valid = valid and data[i] < ChunkBuilder.SIZE and data[i + 1] < ChunkBuilder.SIZE and data[i + 2] in [1, 2, 3, 4, 5]
				total += 1
		ok("%d garden and park tree positions belong to their chunks" % total, valid and total > 0)
	_ground(city, home, full)
	_houses(city, home)
	_bridges(city, home, full)
	_threads(dir, home)
	if full:
		_renewed(city)
		_everything(city)
	print("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad)
	quit(mini(bad, 1))


func _ground(city: City, home: Vector2, full: bool) -> void:
	var start := Time.get_ticks_usec()
	var y := city.height(home)
	var first := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	for i in 10000:
		city.height(home + Vector2(i % 100, i / 100))
	print("      ground: first %.2f ms, then %.2f us each" % [first / 1000.0, (Time.get_ticks_usec() - start) / 10000.0])
	ok("Oberkassel lies %.1f m high" % y, y > 31.0 and y < 38.0)
	ok("ground is ready for the main thread at once", first < 8000)
	var seam := 0.0                                 # both sides of tile borders agree
	for i in 200:
		var p := Vector2(-1024.0, home.y - 100.0 + i)
		seam = maxf(seam, absf(city.height(p - Vector2(0.001, 0)) - city.height(p + Vector2(0.001, 0))))
	ok("no step at a tile border (%.3f m)" % seam, seam < 0.02)
	if full:
		# river, dike crown and hinterland across the left bank at Oberkassel
		var rhine := city.height(City.place(51.2290, 6.7665))
		ok("the Rhine is lower than Oberkassel (%.1f m)" % rhine, rhine < y - 3.0 and rhine > 20.0)
		var grafenberg := city.height(City.place(51.2487, 6.8480))
		ok("the Grafenberg rises to the east (%.1f m)" % grafenberg, grafenberg > 80.0)


func _houses(city: City, home: Vector2) -> void:
	var box := Rect2((home / 96.0).floor() * 96.0, Vector2(96, 96))
	var start := Time.get_ticks_usec()
	var list := city.houses(box)
	var cold := Time.get_ticks_usec() - start
	var worst := 0
	var most := 0
	var all := []
	city.houses(box.grow(384.0))                    # everything loaded
	for x in range(-4, 5):
		for y in range(-4, 5):
			start = Time.get_ticks_usec()
			list = city.houses(Rect2(box.position + Vector2(x, y) * 96.0, box.size))
			var took := Time.get_ticks_usec() - start
			if took > worst:
				worst = took
				most = list.size()
			all.append_array(list)
	print("      houses: first chunk %.1f ms with loading, slowest later %.2f ms (%d houses)" % [cold / 1000.0, worst / 1000.0, most])
	ok("%d houses around Oberkassel" % all.size(), all.size() > 300)
	ok("chunk boxes give the same houses as one large box", city.houses(Rect2(box.position - Vector2.ONE * 384.0, Vector2.ONE * 864.0)).size() == all.size())
	_judge(city, all)


## Every house against the contract with Houses.
func _judge(city: City, all: Array) -> void:
	var ids := {}
	var wrong := {turn = 0, use = 0, tall = 0, base = 0, roof = 0, out = 0, first = 0, flat = 0}      # `out` and `flat` count oddities of the survey, about one wall in a thousand
	var walls := 0
	var cover := 0.0
	var area := 0.0
	for h: Dictionary in all:
		ids[h.id] = true
		var ring: PackedVector2Array = h.ring
		if ring.size() < 3 or Geometry2D.is_polygon_clockwise(ring): wrong.turn += 1
		if h.use < 0 or h.use > 11: wrong.use += 1
		if h.tall < 0.3 or h.tall > 250.0: wrong.tall += 1
		var mid := Vector2.ZERO
		for p in ring: mid += p / ring.size()
		if absf(city.height(mid) - h.base) > 2.5: wrong.base += 1
		var top := -INF
		var roof := 0.0
		for i in range(0, h.roof.size(), 3):
			var n: Vector3 = (h.roof[i + 1] - h.roof[i]).cross(h.roof[i + 2] - h.roof[i])
			if n.y < -0.02 * n.length(): wrong.roof += 1
			roof += n.y / 2.0
			for k in 3: top = maxf(top, h.roof[i + k].y)
		if absf(top - h.base - h.tall) > 0.05: wrong.tall += 1
		var foot := 0.0
		for i in ring.size(): foot += (ring[i] - ring[0]).cross(ring[(i + 1) % ring.size()] - ring[0]) / 2.0
		cover += absf(roof - foot)
		area += foot
		for w: PackedVector3Array in h.walls:
			walls += 1
			if w.size() < 3:
				wrong.flat += 1
				continue
			var n := Vector3.ZERO
			for i in range(1, w.size() - 1): n += (w[i] - w[0]).cross(w[i + 1] - w[0])
			n = n.normalized()
			var right := Vector3.UP.cross(n)
			for p in w:
				if absf((p - w[0]).dot(n)) > 0.08: wrong.flat += 1; break
			for p in w:
				if p.y < w[0].y - 0.05 or p.y < w[0].y + 0.01 and (p - w[0]).dot(right) < -0.05: wrong.first += 1; break
			# just outside the foot of an outer wall there is no house, just inside there is
			var foot_mid := Vector2.ZERO
			var low := 0
			for p in w:
				if p.y < w[0].y + 0.05:
					foot_mid += Vector2(p.x, p.z)
					low += 1
			foot_mid /= low
			var o := Vector2(n.x, n.z).normalized() * 0.12
			if low == 2 and w[0].y < h.base + 0.05 and Geometry2D.is_point_in_polygon(foot_mid + o, ring) and not Geometry2D.is_point_in_polygon(foot_mid - o, ring): wrong.out += 1
	var n := all.size()
	print("      %d houses, %d walls; exceptions: %s" % [n, walls, wrong])
	ok("ids are unique", ids.size() == n)
	ok("footprints turn like those of OsmLand", wrong.turn == 0)
	ok("uses, heights and tops are sound", wrong.use == 0 and wrong.tall == 0)
	ok("houses stand on the ground", wrong.base < n * 0.02)
	ok("roofs look up, but for a few overhangs", wrong.roof <= n * 0.02)
	ok("roofs cover the footprints (%.1f %% off)" % (cover / area * 100.0), cover < area * 0.03)
	ok("walls are plane, look outward and start at the lower left", wrong.flat <= walls * 0.003 and wrong.out <= walls * 0.003 and wrong.first <= walls * 0.001)


func _bridges(city: City, home: Vector2, full: bool) -> void:
	var list := city.bridges(Rect2(home - Vector2.ONE * 1500.0, Vector2.ONE * 3000.0))
	ok("%d bridges near Oberkassel" % list.size(), list.size() > 0)
	if full:
		var p := City.place(51.2310, 6.7640)         # the Oberkasseler Brücke
		var decks := city.bridges(Rect2(p - Vector2.ONE * 60.0, Vector2.ONE * 120.0))
		var deck := 0.0
		for d in decks: deck = maxf(deck, d.base + d.tall)
		print("      Oberkasseler Bruecke: %d decks, top %.1f m" % [decks.size(), deck])


## Many threads ask at once on a fresh pack, with more tiles in use than are kept.
func _threads(dir: String, home: Vector2) -> void:
	var one := City.open(dir)
	var expect := []
	var ask := func(c: City, i: int) -> Array:
		var p := home + Vector2((i * 7) % 10 - 5, (i * 3) % 8 - 4) * 700.0
		var sum := 0
		for h in c.houses(Rect2(p, Vector2(96, 96))): sum += h.id % 1000003 + h.walls.size()
		return [sum, c.height(p)]
	for i in 80: expect.append(ask.call(one, i))
	var city := City.open(dir)
	var got := []
	got.resize(80)
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: got[i] = ask.call(city, i), 80, 8, true)
	var slow := 0
	var times := PackedInt64Array()
	while not WorkerThreadPool.is_group_task_completed(task):
		var start := Time.get_ticks_usec()
		city.height(home)
		times.append(Time.get_ticks_usec() - start)
	WorkerThreadPool.wait_for_group_task_completion(task)
	ok("eight threads get the same answers as one", got == expect)
	times.sort()                                    # the machine may be busy with other things, so no single value counts
	for t in times: slow += int(t > 2000)
	print("      %d heights meanwhile, longest %.1f ms" % [times.size(), times[-1] / 1000.0])
	ok("the main thread does not wait for them (%d over 2 ms)" % slow, slow <= 3)
	ok("old tiles are dropped", city._houses.size() <= City.KEEP_HOUSES and city._ground.size() <= City.KEEP_GROUND)


## tools/renew_houses.py: houses of the newer model are there, those pulled down since are not, and nobody lives in a stump.
func _renewed(city: City) -> void:
	var at := func(lat: float, lon: float) -> float:
		var p := City.place(lat, lon)
		var top := 0.0
		for h: Dictionary in city.houses(Rect2(p - Vector2.ONE * 90.0, Vector2.ONE * 180.0)):
			if Geometry2D.is_point_in_polygon(p, h.ring):
				top = maxf(top, h.tall)
		return top
	ok("new houses stand in Heerdt", at.call(51.23677, 6.72068) > 20.0 and at.call(51.23818, 6.72695) > 20.0)
	ok("demolished ones are gone", at.call(51.241402, 6.719466) == 0.0 and at.call(51.238908, 6.733244) == 0.0)
	ok("no brick wall on the footbridge at the Strauchbusch", at.call(51.240361, 6.738457) == 0.0 and at.call(51.24046, 6.738495) == 0.0)
	var stumps := 0
	for x in range(-14, 16):
		for y in range(-14, 7):
			for h: Dictionary in city.houses(Rect2(Vector2(x, y) * 1024.0, Vector2.ONE * 1024.0)):
				if h.code == 310011000 and h.tall < 2.3 and h.ring.size() > 2:
					var area := 0.0
					for i in h.ring.size(): area += (h.ring[i] - h.ring[0]).cross(h.ring[(i + 1) % h.ring.size()] - h.ring[0]) / 2.0
					stumps += int(absf(area) > 40.0)
	ok("hardly any homes are left as stumps (%d)" % stumps, stumps < 30)
	var holes := 0
	for x in range(-4, 3):
		for y in range(-3, 4):
			for h: Dictionary in city.houses(Rect2(Vector2(x, y) * 1024.0, Vector2.ONE * 1024.0)):
				for w: PackedVector3Array in h.walls:
					if Vector2(w[0].x, w[0].z).distance_to(Vector2(w[1].x, w[1].z)) > 1.0 and absf(w[0].y - w[1].y) > 1.0 and minf(w[0].y, w[1].y) < h.base + 0.3:
						holes += 1
	ok("few walls have a slanting foot, which may be a hole (%d)" % holes, holes < 60)


## Samples of the whole pack.
func _everything(city: City) -> void:
	var some := []
	var low := INF
	var high := -INF
	var slowest := 0
	for key: Vector2i in city._there:
		var p := Vector2(key) * city.size
		var start := Time.get_ticks_usec()
		var list := city.houses(Rect2(p + Vector2(400, 400), Vector2(96, 96)))
		slowest = maxi(slowest, Time.get_ticks_usec() - start)
		some.append_array(list)
		for i in 64:
			var y := city.height(p + Vector2(i % 8, i / 8) * 128.0)
			low = minf(low, y)
			high = maxf(high, y)
	print("      slowest tile %.1f ms, ground from %.1f to %.1f m" % [slowest / 1000.0, low, high])
	ok("ground is sound everywhere", low > 15.0 and high < 200.0)
	_judge(city, some)

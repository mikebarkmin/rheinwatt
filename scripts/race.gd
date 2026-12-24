class_name Race extends Node3D
## Now and then a short race: eight others and the rider. The others sit in the slipstream, take turns at the front, attack and
## sprint. They follow the same physics as the rider; their power is a share of the rider's FTP.
signal over(place: int)

const LONG := 4000.0
const LEAST := 1500.0                 # a route must have this much left
const EASE := 0.98                    # so that somebody who rides at their FTP and uses the slipstream is in it for the win
## name, figure, colour, steady power, power of the sprint, metres from the finish at which it begins, bicycle
const FIELD := [
	["Mika", "man", "ffb633", 0.96, 1.40, 260.0, "steel"], ["Liv", "woman", "21dabe", 1.00, 1.55, 240.0, "aero"], ["Sam", "man", "f579c6", 1.04, 1.65, 220.0, "gravel"],
	["Noor", "woman", "7aa7ff", 0.97, 1.70, 170.0, "road"], ["Jonas", "man", "8fd14f", 1.02, 1.35, 380.0, "road"], ["Aylin", "woman", "ff7a59", 0.99, 1.50, 300.0, "cross"],
	["Theo", "man", "c9b6ff", 0.94, 1.60, 200.0, "road"], ["Ida", "woman", "f0f0f0", 1.03, 1.45, 330.0, "aero"]]
const LANES := [0.0, 0.8, 1.5, 2.2]    # metres left of the rider's line

class Rider:
	var id := 0
	var engine := RideEngine.new()
	var bike: Cyclist
	var tag: Label3D
	var line := Glide.new()
	var lane := 0
	var side := 0.0
	var led := 0.0                     # seconds at the front
	var rest := 0.0                    # seconds of an easier turn behind
	var attack := -1.0                 # metres to go at which they try to ride away
	var effort := 0.0                  # seconds of it left
	var sprinting := 0.0
	var time := 0.0                    # at the finish, 0: still riding
	var crank := 0.0

var on := false
var riders: Array[Rider] = []
var countdown := 0.0
var finish := 0.0
var time := 0.0
var ftp := 200.0
var place_now := 1
var left := 0.0
var result := ""
var linger := 0.0                     # seconds they are still seen afterwards
var _rng := RandomNumberGenerator.new()
var _tick := 0


func _init() -> void:
	hide()


func _build() -> void:
	Cyclist.folder = "light/"
	for i in FIELD.size():
		var f: Array = FIELD[i]
		var c: String = f[2]
		var r := Rider.new()
		r.id = i
		r.bike = Cyclist.new(f[6], f[1], {"helmet": {"model": ["vented", "aero", "vented", "urban"][i % 4], "colors": [c, "ffffff", "26305e"]},
			"jersey": {"model": ["short", "long"][i % 2], "colors": [c, ["ffffff", "26305e", "3a4058"][i % 3], "ffffff"], "pattern": ["hoops", "plain", "stripe"][i % 3]},
			"bibs": {"model": "shorts", "colors": ["26305e", c, "ffffff"]}, "hair": {"colors": [["221d2e", "f0c860", "9aa3b8", "5a3a2a"][i % 4]]}})
		add_child(r.bike)
		r.bike.show_on_computer("", "")
		r.tag = Label3D.new()
		r.tag.text = f[0]
		r.tag.modulate = Color(c)
		r.tag.outline_modulate = Color("171329")
		r.tag.font_size = 34
		r.tag.outline_size = 12
		r.tag.fixed_size = true
		r.tag.pixel_size = 0.0008
		r.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		r.tag.position.y = 2.0
		r.bike.add_child(r.tag)
		riders.append(r)
	Cyclist.folder = ""


func can(route: Route, d: float) -> bool:
	return route is Roam or route.length - d > LEAST + 60.0


func start(route: Route, player: RideEngine, watts: float) -> void:
	if riders.is_empty(): _build()
	ftp = watts
	countdown = 5.0
	time = 0.0
	result = ""
	linger = 0.0
	finish = player.distance + LONG if route is Roam else minf(player.distance + LONG, route.length - 30.0)
	left = finish - player.distance
	var first := maxf(12.0 - player.distance, 0.0)
	var grid := range(FIELD.size())
	grid.shuffle()
	for i in riders.size():
		var r := riders[i]
		var gap: float = [10.0, 7.5, 5.0, 2.5, -2.5, -5.0, -7.5, -10.0][grid[i]]
		r.engine.reset()
		r.engine.mass = player.mass
		r.engine.distance = player.distance + gap + first
		r.line = Glide.new()
		r.lane = grid[i] % 2
		r.side = LANES[r.lane]
		r.led = 0.0
		r.rest = 0.0
		r.effort = 0.0
		r.sprinting = 0.0
		r.time = 0.0
		r.attack = _rng.randf_range(700.0, 2800.0) if i % 3 == 1 else -1.0
	on = true
	show()


func stop() -> void:
	on = false
	linger = 0.0
	hide()


func shelter(d: float) -> float:
	var best := 0.0
	if on:
		for r in riders: best = maxf(best, preload("res://scripts/pace_group.gd").shelter_behind(r.engine.distance - d))
	return best


func step(route: Route, player: RideEngine, dt: float) -> void:
	if not on:
		if linger > 0.0:
			linger -= dt
			for r in riders: r.engine.step(ftp * 0.5, route.grade_at(minf(r.engine.distance, route.length - 1.0)), dt)
			if linger <= 0.0: hide()
		return
	left = finish - player.distance
	if countdown > 0.0:                    # rolling start
		countdown = maxf(countdown - dt, 0.0)
		for r in riders:
			r.engine.speed = player.speed
			r.engine.distance += player.speed * dt
		_rank(player.distance)
		return
	time += dt
	_tick += 1
	var front := player.distance
	for r in riders: if r.time == 0.0: front = maxf(front, r.engine.distance)
	for r in riders: _ride(r, route, player, front, dt)
	_rank(player.distance)
	if player.distance >= finish: _end()


func _ride(r: Rider, route: Route, player: RideEngine, front: float, dt: float) -> void:
	var e := r.engine
	var next := INF                       # to the wheel in front
	var pace := 0.0
	for o in riders:
		var gap := o.engine.distance - e.distance
		if o != r and gap > 0.01 and gap < next:
			next = gap
			pace = o.engine.speed
	if player.distance - e.distance > 0.01 and player.distance - e.distance < next:
		next = player.distance - e.distance
		pace = player.speed
	var f: Array = FIELD[r.id]
	var steady: float = ftp * f[3] * EASE
	var togo := finish - e.distance
	var power := steady
	if r.time > 0.0:
		power = ftp * 0.4
	elif togo < f[5]:                     # the sprint fades
		r.sprinting += dt
		power = ftp * f[4] * (1.0 - 0.25 * clampf((r.sprinting - 12.0) / 20.0, 0.0, 1.0))
	elif r.effort > 0.0:
		r.effort -= dt
		power = steady * 1.32
		if r.effort <= 0.0: r.rest = 15.0
	elif togo < r.attack:
		r.attack = -1.0
		r.effort = 16.0
	elif next < 7.0:                      # on a wheel: just enough to stay there
		var grade := route.grade_at(minf(e.distance, route.length - 1.0))
		var force := e.mass * RideEngine.G * (grade + e.crr) + 0.5 * RideEngine.AIR * RideEngine.CDA * e.air * (1.0 - e.shelter) * e.speed * e.speed
		power = clampf(force * e.speed / RideEngine.EFFICIENCY + (pace + (next - 2.4) * 0.35 - e.speed) * e.mass * 2.0, 0.0, steady * 1.22)
		r.led = 0.0
		if next < 3.5 and pace * 3.6 < 18.0 and grade < 0.02 or force * e.speed < steady * 0.45: power = maxf(power, steady)      # nobody waits behind a slow one
	elif front - e.distance > 7.0:
		power = steady * 1.12             # back to the others
	else:
		r.led += dt
		if r.led > 22.0 + r.id * 2.0:
			r.led = 0.0
			r.rest = 9.0
	if r.rest > 0.0:
		r.rest -= dt
		if next >= 7.0 and togo > f[5]: power = steady * 0.78
	var lag := e.distance - player.distance
	if lag > 7.0 and lag < 150.0 and finish - front > 600.0 and r.effort <= 0.0:      # a gap that can still be closed: those in front ease until the bunch is one again
		power = minf(power, steady * 0.70)
	e.shelter = preload("res://scripts/pace_group.gd").shelter_behind(next)
	e.crr = player.crr
	var at := minf(e.distance, route.length - 1.0)
	if (_tick + r.id) % 12 == 0: e.limit = route.bend_limit(at, e.speed)
	e.step(power, route.grade_at(at), dt)
	if r.time == 0.0 and e.distance >= finish: r.time = time


func _rank(d: float) -> void:
	place_now = 1
	for r in riders: if r.time > 0.0 or r.engine.distance > d: place_now += 1


func _end() -> void:
	on = false
	linger = 14.0
	var first := time
	var winner := ""
	for r in riders:
		if r.time > 0.0 and r.time < first:
			first = r.time
			winner = FIELD[r.id][0]
	result = Lang.t("You win the race!") if place_now == 1 else Lang.t("%s of %d  ·  %s wins, %.1f s ahead", [nth(place_now), riders.size() + 1, winner, time - first])
	over.emit(place_now)


static func nth(n: int) -> String:
	return "%d." % n if Lang.current() == "de" else "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n, "th")]


func place(route: Route, d: float, own: float, speed: float, dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var named: Rider = null                  # only the next one ahead has a name to read, the others would cover each other
	for r in riders: if r.engine.distance > own + 1.5 and (named == null or r.engine.distance < named.engine.distance): named = r
	for r in riders:
		var at := r.engine.distance + (d - own)          # the picture runs a little behind the physics, for all alike
		r.bike.visible = at >= 0.0 and at < route.length - 1.0 and absf(at - d) < 260.0 and at - d > -14.0
		r.tag.visible = r == named and at - d < 200.0
		if not r.bike.visible: continue
		var taken := {}
		if absf(at - d) < 2.3: taken[0] = true           # that is where the rider is
		for o in riders:
			if o != r and absf(o.engine.distance - r.engine.distance) < 2.1 and (o.id < r.id or o.lane == r.lane and o.side < r.side): taken[o.lane] = true
		if taken.has(r.lane):
			for l in LANES.size():
				if not taken.has(l):
					r.lane = l
					break
		elif r.lane > 0 and not taken.has(r.lane - 1) and _tick % 90 == r.id * 7: r.lane -= 1
		r.side = move_toward(r.side, LANES[r.lane], dt * 1.4)
		var way := r.line.step(route, at)
		var basis := Basis.looking_at(way.dir)
		var room := maxf(route.half_at(at) + r.line.offset - 0.3, 0.3)
		var shift := r.side * minf(1.0, room / LANES[-1])
		r.bike.transform = Transform3D(basis, way.pos - basis.x * shift + Vector3.UP * 0.015)
		r.bike.rotate_object_local(Vector3.BACK, clampf(atan(way.bend * speed * speed / 9.81), -0.42, 0.42))
		if cam and cam.global_position.distance_to(r.bike.global_position + Vector3.UP) < 2.0: r.bike.visible = false      # not right before the lens
		r.crank = fmod(r.crank + dt * TAU * (1.35 + 0.05 * (r.id % 4) + (0.35 if r.sprinting > 0.0 and r.time == 0.0 else 0.0)), TAU)
		r.bike.pose(r.crank, at * TAU / r.bike.kit.wheel)

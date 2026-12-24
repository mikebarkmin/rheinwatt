extends Node3D
## Other cyclists, met along the way. One comes into view far ahead, you close the gap, they say hello, and you
## may follow, sprint or just ride on; then you are alone again for a while. Every fourth time it is all three.
## They share the player's route and floating origin. The leader sets a power target. A sprint gives the
## opponent independent physics.
signal greeted                          # the card on screen has something new to say

enum Stage {ALONE, AHEAD, MEETING, PARTING, CHASE}      # CHASE: during an interval of a workout, see chase.gd
const FIRST := 350.0                    # metres until the first meeting
const PAUSE := [900.0, 1700.0]          # and between two of them
const FAR := 110.0                      # where somebody comes into view
const CALLED := 35.0                    # or, when called
const DECIDE := 20.0                    # seconds to answer
const HELLO := {
	"Mika": ["Hey! Easy day today?", "Nice day for a ride!", "Come along, no rush."],
	"Liv": ["Good pace! Shall we?", "Take my wheel if you like.", "Fancy a little race?"],
	"Sam": ["Think you can hold this?", "Finally, some competition!", "Ready to suffer?"]}
const GROUP_HELLO := ["Room for one more!", "Join the bunch!"]
const BYE := ["See you around!", "Ride safe!", "Until next time!"]

# Ordered by difficulty. The selector displays the index plus one as the level.
const NAMES := ["Mika", "Liv", "Sam"]
const COLORS := [Color("ffb633"), Color("21dabe"), Color("f579c6")]
const PACE := [0.60, 0.75, 0.90]
const SPRINT := [1.05, 1.25, 1.50]
const SECONDS := 15.0
const GAPS := [7.0, 15.0, 24.0]
var bikes: Array[Cyclist] = []
var lines: Array[Glide] = []
var gaps := GAPS.duplicate()
var selected := 0
var ftp := 200
var following := false
var racing := false
var lining_up := false
var countdown := 0.0
var remaining := 0.0
var result := ""
var victory := false
var result_time := 0.0
var rival := RideEngine.new()
var margin := 0.0
var elapsed := 0.0
var stage := Stage.ALONE
var crew: Array[int] = []               # who is on the road now
var ahead := FIRST                      # metres to ride until somebody turns up
var waited := 0.0
var words := ""
var met := 0
var won := 0
var sprints := 0
var tags: Array[Label3D] = []
var memory := Rivals.new()
var asked_again := false
var away := false                        # who parts rides ahead instead of falling behind
var quiet := false                       # nobody turns up during a workout


func _init() -> void:
	hide()
	Cyclist.folder = "light/"         # only seen from some metres away
	for i in NAMES.size():
		var bike := Cyclist.new(["steel", "aero", "gravel"][i], "woman" if i == 1 else "man", _outfit(i))
		add_child(bike)
		bikes.append(bike)
		lines.append(Glide.new())
		bike.show_on_computer("", "")
		var tag := Label3D.new()             # readable from far away
		tag.text = NAMES[i]
		tag.modulate = COLORS[i]
		tag.outline_modulate = Color("171329")
		tag.font_size = 44
		tag.outline_size = 14
		tag.fixed_size = true
		tag.pixel_size = 0.0009
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.05
		bike.add_child(tag)
		tags.append(tag)
	Cyclist.folder = ""


## Everybody wears their own colour and something else, and has their own face.
func _outfit(i: int) -> Dictionary:
	var c: String = COLORS[i].to_html(false)
	return [
		{"hair": {"model": "curls", "colors": ["221d2e"]}, "eyes": {"colors": ["8a5028"]}, "glasses": {"model": "round", "colors": ["c99a52", "5a3a2a"]},
			"helmet": {"model": "urban", "colors": [c, "ffffff", "3a4058"]}, "jersey": {"model": "loose", "colors": [c, "3a4058", "ffffff"], "pattern": "plain"},
			"bibs": {"model": "loose", "colors": ["3a4058", c, "ffffff"]}, "gloves": {"model": "none"}, "shoes": {"model": "lace", "colors": ["ffffff", c]}},
		{"hair": {"model": "braids", "colors": ["f0c860"]}, "eyes": {"colors": ["3a9a3c"]},
			"helmet": {"model": "vented", "colors": [c, c, "ffffff"]}, "jersey": {"model": "short", "colors": [c, "ffffff", "26305e"], "pattern": "hoops"},
			"bibs": {"model": "knee", "colors": ["26305e", c, "ffffff"]}, "gloves": {"model": "long", "colors": ["26305e", c]}, "shoes": {"model": "road", "colors": ["ffffff", c]}},
		{"hair": {"model": "undercut", "colors": ["9aa3b8"]}, "eyes": {"colors": ["c83c78"]}, "glasses": {"model": "shield", "colors": ["ffffff", "d0489a"]},
			"helmet": {"model": "aero", "colors": [c, "3a4058", "ffffff"]}, "jersey": {"model": "long", "colors": ["3a4058", c, "ffffff"], "pattern": "stripe"},
			"bibs": {"model": "shorts", "colors": ["3a4058", c, "3a4058"]}, "gloves": {"model": "short", "colors": ["3a4058", c]}, "shoes": {"model": "cover", "colors": [c, "ffffff"]}},
	][i].merged({"tape": {"pattern": ["spiral", "plain", "own"][i], "colors": [["ffffff", c], [c, ""], ["", ""]][i]},
		"bottle": {"model": ["steel", "wide", "aero"][i], "pattern": ["skyline", "hoops", "plain"][i], "colors": [c, "ffffff", "3a4058", c], "two": i == 1}, "neon": {"model": ["none", "both", "wheels"][i], "colors": [c, c]}})


func reset(watts: int) -> void:
	ftp = watts
	selected = 0
	gaps = GAPS.duplicate()
	elapsed = 0.0
	result_time = 0.0
	following = false
	racing = false
	stage = Stage.ALONE
	crew.clear()
	ahead = FIRST
	met = 0
	won = 0
	sprints = 0
	for i in lines.size():
		lines[i] = Glide.new()
	show()


func target() -> int:
	return roundi(ftp * PACE[selected])


func challenge() -> int:
	return roundi(ftp * SPRINT[selected] * memory.form(NAMES[selected]))


## Who turns up next. While somebody is there it is them.
func cycle() -> void:
	if stage == Stage.ALONE or stage == Stage.PARTING:
		selected = (selected + 1) % NAMES.size()
		result_time = 0.0


## Somebody comes into view `far` metres ahead.
func appear(far := FAR) -> void:
	crew.assign(range(NAMES.size()) if met % 4 == 3 else [selected])
	for i in crew:
		gaps[i] = far + GAPS[posmod(i - selected, NAMES.size())] - GAPS[0]
		lines[i] = Glide.new()
	stage = Stage.AHEAD
	away = false
	asked_again = false
	waited = 0.0
	result_time = 0.0
	greeted.emit()


## Somebody to catch during an interval.
func chase(i: int, metres: float) -> void:
	selected = i
	crew.assign([i])
	gaps[i] = metres
	lines[i] = Glide.new()
	following = false
	racing = false
	away = false
	result_time = 0.0
	stage = Stage.CHASE


func end_chase(caught: bool) -> void:
	if stage != Stage.CHASE: return
	stage = Stage.PARTING
	away = not caught
	words = ""
	waited = 5.0


func part() -> void:
	following = false
	racing = false
	if stage != Stage.MEETING:
		return
	stage = Stage.PARTING
	words = BYE.pick_random()
	waited = 0.0
	greeted.emit()


## The rider takes another street from `far` metres ahead on, or turns round: whoever was beyond it is gone.
func detour(far: float) -> void:
	if stage == Stage.AHEAD and gaps[selected] > far:
		_alone(250.0)


func _alone(metres: float) -> void:
	stage = Stage.ALONE
	crew.clear()
	ahead = metres
	greeted.emit()


func _advance(route: Route, player: RideEngine, dt: float) -> void:
	waited += dt
	match stage:
		Stage.ALONE:
			ahead -= 0.0 if quiet else player.speed * dt
			if ahead <= 0.0:
				if route.length - player.distance > FAR + 350.0:
					appear()
				else:
					ahead = 50.0
		Stage.AHEAD:
			if gaps[selected] < GAPS[0] + 1.5:
				stage = Stage.MEETING
				met += 1
				waited = 0.0
				var known := memory.words(NAMES[selected])
				words = known if crew.size() == 1 and known != "" else (GROUP_HELLO if crew.size() > 1 else HELLO[NAMES[selected]]).pick_random()
				greeted.emit()
		Stage.MEETING:
			if following or racing:
				waited = 0.0
			elif result_time > 0.0:
				waited = DECIDE - (1.0 if asked_again else 9.0)        # the result is read; once they ask for a rematch, then they are off
				words = "Rematch?"
			elif player.speed < 1.0:
				waited -= dt                 # nobody rides away from a stop
			if waited > DECIDE:
				part()
		Stage.PARTING:
			if gaps[selected] < -40.0 or gaps[selected] > 200.0 or waited > 25.0:
				selected = (selected + 1) % NAMES.size()
				_alone(randf_range(PAUSE[0], PAUSE[1]))


func sprint() -> void:
	if stage != Stage.MEETING:
		return
	following = false
	racing = not racing
	if racing:
		sprints += 1
		asked_again = result_time > 0.0 or words == "Rematch?"
	else: waited = 0.0
	lining_up = true
	countdown = 3.0
	remaining = SECONDS
	margin = 0.0
	result_time = 0.0


func step(route: Route, player: RideEngine, dt: float) -> void:
	elapsed += dt
	result_time -= dt
	_advance(route, player, dt)
	if racing:
		if countdown > 0.0:
			# Let a distant opponent coast until we can line up without reversing.
			lining_up = gaps[selected] > player.speed * countdown + 0.01
			var closing := minf(player.speed, gaps[selected] / countdown)
			gaps[selected] = move_toward(gaps[selected], 0.0, closing * dt)
			if not lining_up:
				countdown = maxf(0.0, countdown - dt)
			rival.mass = player.mass
			rival.speed = player.speed
			rival.distance = player.distance
		else:
			rival.shelter = shelter_behind(player.distance - rival.distance)
			rival.crr = player.crr
			rival.limit = route.bend_limit(rival.distance, rival.speed)
			rival.step(challenge(), route.grade_at(rival.distance), dt)
			margin = player.distance - rival.distance
			remaining -= dt
			if remaining <= 0.0 or player.distance >= route.length - 6.0 or rival.distance >= route.length - 6.0:
				victory = margin >= 0.05
				result = Lang.t("Tie") if absf(margin) < 0.05 else Lang.t("You win") if margin > 0 else Lang.t("%s wins", NAMES[selected])
				result += Lang.t("  ·  %.1f m", absf(margin))
				if margin >= 0.05: won += 1
				memory.sprinted(NAMES[selected], margin)
				racing = false
				result_time = 6.0
				greeted.emit()
	for i in crew:
		var slot := posmod(i - selected, bikes.size())
		var goal: float = GAPS[slot] + 0.65 * sin(elapsed * 0.45 + i)
		if slot == 0 and following:
			goal = 5.0
		if slot == 0 and racing:
			if countdown <= 0.0:
				gaps[i] = -margin
		elif stage == Stage.AHEAD:           # they roll along easily, you catch up
			gaps[i] = move_toward(gaps[i], goal, dt * player.speed * (0.45 if gaps[selected] > 25.0 else 0.25))
		elif stage == Stage.PARTING:         # they let you go
			gaps[i] = move_toward(gaps[i], 220.0 if away else -60.0, dt * minf(player.speed * 0.4, 2.5))
		elif stage == Stage.CHASE:
			pass                             # main says how far
		else:
			gaps[i] = move_toward(gaps[i], goal, dt * minf(3.0, player.speed))


const SHELTER := 0.32                   # of the air resistance, right behind somebody
const REACH := 14.0                     # and none any more from here on

static func shelter_behind(gap: float) -> float:
	return SHELTER * smoothstep(0.8, 1.8, gap) * (1.0 - smoothstep(5.5, REACH, gap))


## How much of the wind the others keep off the rider.
func shelter() -> float:
	var best := 0.0
	for i in crew:
		best = maxf(best, shelter_behind(gaps[i]))
	return best


func place(route: Route, d: float, speed: float) -> void:
	for i in bikes.size():
		var bike := bikes[i]
		var at: float = d + gaps[i]
		bike.visible = i in crew and at >= 0.0 and at < route.length - 1.0 and gaps[i] > -12.0
		tags[i].visible = i == selected and (stage == Stage.AHEAD or stage == Stage.CHASE or stage == Stage.MEETING and not following and not racing)
		if not bike.visible:
			continue
		var way := lines[i].step(route, at)
		var basis := Basis.looking_at(way.dir)
		# Move left for a pass and give the player space during a sprint.
		var passing := 1.0 - smoothstep(2.5, 6.0, absf(gaps[i]))
		for j in i:
			passing = maxf(passing, 1.0 - smoothstep(2.5, 6.0, absf(gaps[i] - gaps[j])))
		var shift := minf(1.15, route.half_at(at) + lines[i].offset - 0.3)
		var stagger := 0.28 if i == selected else 0.48 if i == 1 else 0.08
		var pos: Vector3 = way.pos - basis.x * lerpf(minf(shift, stagger), shift, passing)
		bike.transform = Transform3D(basis, pos + Vector3.UP * 0.015)
		bike.rotate_object_local(Vector3.BACK, clampf(atan(way.bend * speed * speed / 9.81), -0.42, 0.42))
		bike.pose(at * TAU / (5.8 + i * 0.3), at * TAU / bike.kit.wheel)

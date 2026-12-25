class_name Workout extends RefCounted
## Interval training from the rider's FTP. A step: name, seconds, share of the FTP at its beginning and end, and then maybe
## {rpm = [lowest, highest]} or {pulse = 2 (the zone)}. Tours have steps that end at a place instead: {end = metres}, see tours.gd.
## Own workouts are .zwo files in user://workouts, see own_workouts.gd.

const LIST := {
	"easy": ["Easy spin · 30 min", "Loosens the legs, 55 to 65 %", [["Warm up", 300, .45, .60], ["Easy", 1200, .62, .62], ["Cool down", 300, .58, .42]]],
	"endurance": ["Endurance · 60 min", "One long steady hour at 65 to 75 %", [["Warm up", 480, .45, .65], ["Steady", 1200, .68, .68], ["A little more", 600, .75, .75], ["Steady", 1020, .68, .68], ["Cool down", 300, .60, .42]]],
	"sweetspot": ["Sweet spot 3 × 8 · 45 min", "Three times eight minutes at 90 %", [["Warm up", 480, .45, .75], [3, ["Sweet spot", 480, .90, .90], ["Easy", 180, .55, .55]], ["Cool down", 240, .55, .42]]],
	"threshold": ["Threshold 2 × 12 · 45 min", "Twice twelve minutes at your FTP", [["Warm up", 600, .45, .80], [2, ["Threshold", 720, 1.0, 1.0], ["Easy", 270, .50, .50]], ["Cool down", 120, .55, .42]]],
	"vo2": ["Hard 5 × 3 · 40 min", "Five times three minutes at 115 %", [["Warm up", 600, .45, .80], [5, ["Hard", 180, 1.15, 1.15], ["Easy", 150, .45, .45]], ["Cool down", 150, .55, .42]]],
	"short": ["Short 30/30 · 32 min", "Two rounds of ten times 30 seconds hard, 30 easy", [["Warm up", 480, .45, .80], [10, ["Go", 30, 1.25, 1.25], ["Easy", 30, .50, .50]], ["Easy", 240, .50, .50], [10, ["Go", 30, 1.25, 1.25], ["Easy", 30, .50, .50]]]],
	"eights": ["Long intervals 4 × 8 · 55 min", "Four times eight minutes at 105 %", [["Warm up", 600, .45, .80], [4, ["Hard", 480, 1.05, 1.05], ["Easy", 150, .50, .50]], ["Cool down", 150, .55, .42]]],
	"climber": ["Pyramid · 38 min", "Up to 110 % and down again", [["Warm up", 480, .45, .75], ["1 minute", 60, 1.10, 1.10], ["Easy", 60, .5, .5], ["2 minutes", 120, 1.05, 1.05], ["Easy", 90, .5, .5], ["4 minutes", 240, 1.0, 1.0], ["Easy", 150, .5, .5], ["4 minutes", 240, 1.0, 1.0], ["Easy", 150, .5, .5], ["2 minutes", 120, 1.05, 1.05], ["Easy", 90, .5, .5], ["1 minute", 60, 1.10, 1.10], ["Cool down", 420, .55, .42]]],
	"long": ["Long ride · 90 min", "Endurance with three pieces of ten minutes at 78 %", [["Warm up", 600, .45, .65], ["Steady", 1080, .68, .68], [3, ["A little more", 600, .78, .78], ["Steady", 420, .65, .65]], ["Cool down", 660, .62, .42]]],
	"longer": ["Very long ride · 120 min", "Two hours at 62 to 72 %", [["Warm up", 600, .45, .62], [4, ["Steady", 1080, .66, .66], ["A little more", 420, .72, .72]], ["Cool down", 600, .60, .42]]],
	"pulse": ["Endurance by pulse · 60 min", "The power follows your heart: pulse zone 2 for fifty minutes", [["Warm up", 420, .45, .60], ["By pulse", 2880, .64, .64, {pulse = 2}], ["Cool down", 300, .55, .42]]],
	"force": ["Strong legs 5 × 5 · 50 min", "Five times five minutes at 82 % with only 55 to 65 rpm", [["Warm up", 600, .45, .75], [5, ["Heavy gear", 300, .82, .82, {rpm = [55, 65]}], ["Easy, spin", 150, .50, .50, {rpm = [85, 100]}]], ["Cool down", 150, .50, .42]]],
	"spin": ["Quick legs 8 × 1 · 35 min", "Eight times a minute at 105 to 120 rpm, with little power", [["Warm up", 540, .45, .65], [8, ["Fast", 60, .62, .62, {rpm = [105, 120]}], ["Easy", 105, .55, .55, {rpm = [80, 95]}]], ["Cool down", 240, .55, .42]]],
	"ramp": ["FTP test, ramp · 25 min", "Every minute a little harder until you can no more", []],
	"twenty": ["FTP test, 20 minutes · 45 min", "Twenty minutes as hard as you can hold evenly", [["Warm up", 600, .45, .75], ["Opener", 60, 1.05, 1.05], ["Easy", 240, .50, .50], ["All you have", 1200, 0.0, 0.0], ["Cool down", 600, .50, .40]]],
}
## The same kind of workout with less and more of it: what the training plan climbs, see plan.gd. The lightest first; the ones without a
## plus are in LIST. More minutes come before more watts, because those follow from the next FTP test.
const LADDERS := {
	"sweetspot": ["sweetspot", "sweetspot+1", "sweetspot+2", "sweetspot+3", "sweetspot+4", "sweetspot+5"],
	"threshold": ["threshold", "threshold+1", "threshold+2", "threshold+3", "threshold+4", "threshold+5"],
	"eights": ["eights+1", "eights+2", "eights+3", "eights", "eights+4"],
	"vo2": ["vo2+1", "vo2", "vo2+2", "vo2+3", "vo2+4"],
	"short": ["short", "short+1", "short+2", "short+3"],
	"force": ["force", "force+1", "force+2"],
	"climber": ["climber"],
}
const STAGES := {
	"sweetspot+1": ["Sweet spot 3 × 10 · 51 min", "Three times ten minutes at 90 %", [["Warm up", 480, .45, .75], [3, ["Sweet spot", 600, .90, .90], ["Easy", 180, .55, .55]], ["Cool down", 240, .55, .42]]],
	"sweetspot+2": ["Sweet spot 3 × 12 · 57 min", "Three times twelve minutes at 90 %", [["Warm up", 480, .45, .75], [3, ["Sweet spot", 720, .90, .90], ["Easy", 180, .55, .55]], ["Cool down", 240, .55, .42]]],
	"sweetspot+3": ["Sweet spot 2 × 20 · 62 min", "Twice twenty minutes at 90 %", [["Warm up", 480, .45, .75], [2, ["Sweet spot", 1200, .90, .90], ["Easy", 300, .55, .55]], ["Cool down", 240, .55, .42]]],
	"sweetspot+4": ["Sweet spot 3 × 15 · 69 min", "Three times a quarter of an hour at 90 %", [["Warm up", 480, .45, .75], [3, ["Sweet spot", 900, .90, .90], ["Easy", 240, .55, .55]], ["Cool down", 240, .55, .42]]],
	"sweetspot+5": ["Sweet spot 3 × 20 · 87 min", "Three times twenty minutes at 90 %", [["Warm up", 480, .45, .75], [3, ["Sweet spot", 1200, .90, .90], ["Easy", 300, .55, .55]], ["Cool down", 240, .55, .42]]],
	"threshold+1": ["Threshold 3 × 10 · 54 min", "Three times ten minutes at 97 %", [["Warm up", 600, .45, .80], [3, ["Threshold", 600, .97, .97], ["Easy", 240, .50, .50]], ["Cool down", 120, .55, .42]]],
	"threshold+2": ["Threshold 2 × 16 · 54 min", "Twice sixteen minutes at 97 %", [["Warm up", 600, .45, .80], [2, ["Threshold", 960, .97, .97], ["Easy", 300, .50, .50]], ["Cool down", 120, .55, .42]]],
	"threshold+3": ["Threshold 3 × 12 · 60 min", "Three times twelve minutes at 97 %", [["Warm up", 600, .45, .80], [3, ["Threshold", 720, .97, .97], ["Easy", 240, .50, .50]], ["Cool down", 120, .55, .42]]],
	"threshold+4": ["Threshold 2 × 20 · 62 min", "Twice twenty minutes at 97 %", [["Warm up", 600, .45, .80], [2, ["Threshold", 1200, .97, .97], ["Easy", 300, .50, .50]], ["Cool down", 120, .55, .42]]],
	"threshold+5": ["Threshold 3 × 15 · 72 min", "Three times a quarter of an hour at 97 %", [["Warm up", 600, .45, .80], [3, ["Threshold", 900, .97, .97], ["Easy", 300, .50, .50]], ["Cool down", 120, .55, .42]]],
	"eights+1": ["Long intervals 4 × 5 · 43 min", "Four times five minutes at 106 %", [["Warm up", 600, .45, .80], [4, ["Hard", 300, 1.06, 1.06], ["Easy", 150, .50, .50]], ["Cool down", 150, .55, .42]]],
	"eights+2": ["Long intervals 4 × 6 · 47 min", "Four times six minutes at 105 %", [["Warm up", 600, .45, .80], [4, ["Hard", 360, 1.05, 1.05], ["Easy", 150, .50, .50]], ["Cool down", 150, .55, .42]]],
	"eights+3": ["Long intervals 4 × 7 · 51 min", "Four times seven minutes at 105 %", [["Warm up", 600, .45, .80], [4, ["Hard", 420, 1.05, 1.05], ["Easy", 150, .50, .50]], ["Cool down", 150, .55, .42]]],
	"eights+4": ["Long intervals 5 × 8 · 65 min", "Five times eight minutes at 104 %", [["Warm up", 600, .45, .80], [5, ["Hard", 480, 1.04, 1.04], ["Easy", 150, .50, .50]], ["Cool down", 150, .55, .42]]],
	"vo2+1": ["Hard 4 × 3 · 35 min", "Four times three minutes at 115 %", [["Warm up", 600, .45, .80], [4, ["Hard", 180, 1.15, 1.15], ["Easy", 150, .45, .45]], ["Cool down", 150, .55, .42]]],
	"vo2+2": ["Hard 4 × 4 · 41 min", "Four times four minutes at 112 %", [["Warm up", 600, .45, .80], [4, ["Hard", 240, 1.12, 1.12], ["Easy", 180, .45, .45]], ["Cool down", 150, .55, .42]]],
	"vo2+3": ["Hard 5 × 4 · 48 min", "Five times four minutes at 112 %", [["Warm up", 600, .45, .80], [5, ["Hard", 240, 1.12, 1.12], ["Easy", 180, .45, .45]], ["Cool down", 150, .55, .42]]],
	"vo2+4": ["Hard 6 × 4 · 55 min", "Six times four minutes at 110 %", [["Warm up", 600, .45, .80], [6, ["Hard", 240, 1.10, 1.10], ["Easy", 180, .45, .45]], ["Cool down", 150, .55, .42]]],
	"short+1": ["Short 30/15 · 30 min", "Two rounds of ten times 30 seconds hard, 15 easy", [["Warm up", 480, .45, .80], [10, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Easy", 180, .50, .50], [10, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Cool down", 240, .55, .42]]],
	"short+2": ["Short 30/15, three rounds · 41 min", "Three rounds of ten times 30 seconds hard, 15 easy", [["Warm up", 480, .45, .80], [10, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Easy", 180, .50, .50], [10, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Easy", 180, .50, .50], [10, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Cool down", 240, .55, .42]]],
	"short+3": ["Short 30/15, long rounds · 47 min", "Three rounds of thirteen times 30 seconds hard, 15 easy", [["Warm up", 480, .45, .80], [13, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Easy", 180, .50, .50], [13, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Easy", 180, .50, .50], [13, ["Go", 30, 1.18, 1.18], ["Easy", 15, .50, .50]], ["Cool down", 240, .55, .42]]],
	"force+1": ["Strong legs 4 × 8 · 57 min", "Four times eight minutes at 84 % with only 55 to 65 rpm", [["Warm up", 600, .45, .75], [4, ["Heavy gear", 480, .84, .84, {rpm = [55, 65]}], ["Easy, spin", 180, .50, .50, {rpm = [85, 100]}]], ["Cool down", 150, .50, .42]]],
	"force+2": ["Strong legs 5 × 8 · 68 min", "Five times eight minutes at 84 % with only 55 to 65 rpm", [["Warm up", 600, .45, .75], [5, ["Heavy gear", 480, .84, .84, {rpm = [55, 65]}], ["Easy, spin", 180, .50, .50, {rpm = [85, 100]}]], ["Cool down", 150, .50, .42]]],
}
const LENGTH := "ride+"            # "ride+75" is an easy ride of 75 minutes, any length is possible
const RAMP := 0.06                 # of the old FTP added every minute
const GIVEN_UP := 10.0             # seconds far below the target that end the ramp
const OF_MINUTE := 0.75            # FTP from the best minute of the ramp
const OF_TWENTY := 0.95            # and from the mean of the twenty minutes

var id := ""
var label := ""                      # its name, without the minutes
var ease := 1.0                     # the rider's own turn at the targets, 0.7 ... 1.3
var by_place := false                # steps end at a place, not after a time
var ftp := 200
var steps := []                    # [name, seconds, from, to, "2/3" or "", extras]
var index := 0
var gone := 0.0                    # seconds in this step
var elapsed := 0.0
var total := 0.0
var result := 0                     # W, what a test has found
var told := false
var ratings := []                    # of the hard steps, see rate()
var advice := Callable()             # (watts) -> "level 6", for bikes with a lever
var _held := PackedFloat32Array()    # watts and rpm of this step, one pair a second
var _second := 0.0
var _below := 0.0
var _watts := PackedFloat32Array()      # of the test, 10 a second
var _gap := 0.0
var turned := 0                     # how often the rider asked for more (+) or less (-)
var zones := [110, 130, 150, 170]   # first pulse of the zones 2 to 5
var _by_pulse := 1.0
var _beat := 0.0
var _pulse := 0.0
var _rpm := 0.0
var _wait := 0.0
var _metres := 0.0
var hit := 0.0                     # seconds within the target


func _init(which := "", watts := 200) -> void:
	var plan := entry(which)
	id = which if not plan.is_empty() else ""
	ftp = watts
	if id == "":
		return
	label = plan[0].get_slice(" · ", 0)
	if id == "ramp":
		steps.append(["Warm up", 300, .45, .50, "", {}])
		for k in 28: steps.append(["Step %d" % (k + 1), 60, .52 + RAMP * k, .52 + RAMP * k, "", {}])
		steps.append(["Cool down", 300, .45, .35, "", {}])
		total = 1500.0
		return
	for s: Array in plan[2]:
		if s[0] is int:
			for k: int in s[0]:
				for one: Array in s.slice(1):
					steps.append(one.slice(0, 4) + ["%d/%d" % [k + 1, s[0]] if one == s[1] else "", one[4] if one.size() > 4 else {}])
		else:
			steps.append(s.slice(0, 4) + ["", s[4] if s.size() > 4 else {}])
	for s: Array in steps:
		total += s[1]


## A workout that is spread over a route: steps from Tours.lay().
static func over(route: Route, effort: String, watts: int, mass: float) -> Workout:
	var w := Workout.new("", watts)
	w.id = "tour-" + effort
	w.label = Tours.EFFORTS[effort][0] + " ride"
	w.by_place = true
	w.steps = Tours.lay(route, effort, watts, mass)
	for s: Array in w.steps: w.total += s[1]
	return w


## [name · minutes, description, steps] of a built-in workout or one of the rider's own, [] if there is none.
static func entry(which: String) -> Array:
	if which.begins_with(OwnWorkouts.PREFIX): return OwnWorkouts.entry(which)
	if which.begins_with(LENGTH): return _ride(clampi(which.trim_prefix(LENGTH).to_int(), 20, 360))
	return LIST.get(which, STAGES.get(which, []))


## An easy ride of so many minutes: steady, and every 25 minutes seven of them a little more.
static func _ride(minutes: int) -> Array:
	var ends := 300 if minutes < 60 else 600
	var steps := [["Warm up", ends, .45, .60]]
	var left := minutes * 60 - 2 * ends
	var easy := .66 if minutes <= 120 else .64
	while left >= 1500 + 600:
		steps.append_array([["Steady", 1080, easy, easy], ["A little more", 420, .72, .72]])
		left -= 1500
	steps.append_array([["Steady", left, easy, easy], ["Cool down", ends, .58, .42]])
	return [Lang.t("Endurance · %d min", minutes), "At a pace at which you could talk", steps]


## "threshold" for "threshold+3".
static func family(which: String) -> String:
	return which.get_slice("+", 0)


static func name_of(which: String) -> String:
	if which.begins_with("tour-"): return Tours.EFFORTS[which.substr(5)][0] + " ride" if Tours.EFFORTS.has(which.substr(5)) else ""
	var e := entry(which)
	return e[0].get_slice(" · ", 0) if not e.is_empty() else ""


func active() -> bool:
	return index < steps.size()


func target() -> int:
	if not active():
		return 0
	var s: Array = steps[index]
	return roundi(_turned(index) * ftp * lerpf(s[2], s[3], gone / s[1]) / 5.0) * 5     # in steps of 5 W, so a trainer is not asked every second


## Share of the planned power. Tests cannot be made easier, nor warming up harder.
func _turned(i: int) -> float:
	if id in ["ramp", "twenty"]: return 1.0
	return clampf(ease * (_by_pulse if steps[i][5].has("pulse") and i == index else 1.0), 0.5, 1.3)


## Easier (-1) or harder (1) by 3 %. Returns false when that is not possible.
func turn(way: int) -> bool:
	if not active() or id in ["ramp", "twenty"]: return false
	var now := clampf(ease + way * 0.03, 0.7, 1.3)
	if is_equal_approx(now, ease): return false
	ease = now
	turned += way
	_held.clear()                      # rate the step from here on
	_second = 0.0
	return true


## The first and last pulse of the zone that this step asks for, or ZERO.
func pulse_goal() -> Vector2i:
	if not active() or not steps[index][5].has("pulse"): return Vector2i.ZERO
	var z: int = steps[index][5].pulse
	return Vector2i(zones[z - 2], zones[z - 1] - 1)


## Lets the power follow the pulse, slowly: the heart takes a minute or two to answer.
func _follow_pulse(dt: float, pulse: float) -> void:
	var goal := pulse_goal()
	if goal == Vector2i.ZERO or pulse <= 0.0 or gone < 90.0: return
	_beat = pulse if _beat <= 0.0 else lerpf(_beat, pulse, 1.0 - exp(-dt / 8.0))
	_wait -= dt
	if _wait > 0.0: return
	var off := goal.x + 2.0 - _beat if _beat < goal.x + 2.0 else goal.y - 2.0 - _beat if _beat > goal.y - 2.0 else 0.0
	if off != 0.0:
		_by_pulse = clampf(_by_pulse + clampf(off * 0.006, -0.05, 0.03), 0.72, 1.25)
		_wait = 40.0


## What the cadence should be now, or ZERO.
func rpm_goal() -> Vector2i:
	if not active() or not steps[index][5].has("rpm"): return Vector2i.ZERO
	return Vector2i(steps[index][5].rpm[0], steps[index][5].rpm[1])


func left() -> float:
	return steps[index][1] - gone if active() else 0.0


## Returns "step" when a new one begins, "tick" for each of the last three seconds, "end" after the last, else "".
func step(dt: float, power: float, cadence := 0.0, pulse := 0.0, metres := 0.0) -> String:
	if not active():
		return ""
	_follow_pulse(dt, pulse)
	_rpm = lerpf(_rpm, cadence, 1.0 - exp(-dt / 1.5))
	_pulse = pulse
	_second += dt
	if _second >= 1.0:
		_second -= 1.0
		_held.append_array([power, cadence])
	if target() == 0 or absf(power - target()) <= maxf(0.06 * target(), 8.0):
		hit += dt
	if testing():
		_gap += dt
		while _gap >= 0.1:
			_gap -= 0.1
			_watts.append(power)
		if id == "ramp":
			_below = _below + dt if gone > 5.0 and power < 0.88 * target() else 0.0
			if _below > GIVEN_UP: return stop_test()
	var before := ceili(left())
	if by_place:
		var from: float = steps[index - 1][5].end if index > 0 else 0.0
		gone = maxf(gone, clampf((metres - from) / maxf(steps[index][5].end - from, 1.0), 0.0, 1.0) * steps[index][1])
		_metres = steps[index][5].end - metres
	else:
		gone += dt
	elapsed += dt
	if left() <= 0.0:
		_rate()
		gone = 0.0
		index += 1
		if id == "twenty" and index == 4 or id == "ramp" and index == steps.size() - 1: _judge()
		return "step" if active() else "end"
	return "tick" if ceili(left()) < before and ceili(left()) <= 3 else ""


## In the part of a test that counts.
func testing() -> bool:
	return active() and (id == "ramp" and index > 0 and index < steps.size() - 1 or id == "twenty" and index == 3)


## A step that is hard and even, and no test.
func hard(i: int) -> bool:
	return i < steps.size() and not id in ["ramp", "twenty"] and steps[i][2] == steps[i][3] and steps[i][2] >= 0.85 and steps[i][1] >= 30


## Mean share of the asked power in the hard steps, 0 if there were none.
func went() -> float:
	var sum := 0.0
	for r: Dictionary in ratings: sum += r.watts / maxf(r.target, 1.0) / ratings.size()
	return sum


const WORDS := ["uneven", "steady", "very steady"]

## How the step went: {watts, off (mean distance from the target, a share), cadence, sway (rpm), grade 0 ... 2}.
func _rate() -> void:
	if hard(index) and _held.size() >= 40:
		var first := 10                       # the first five seconds are for changing the resistance
		var n := (_held.size() - first) / 2
		var goal := float(ftp * steps[index][2] * _turned(index))
		var r := {watts = 0.0, off = 0.0, cadence = 0.0, sway = 0.0, grade = 0, target = roundi(goal)}
		for i in n:
			r.watts += _held[first + i * 2] / n
			r.off += absf(_held[first + i * 2] - goal) / goal / n
			r.cadence += _held[first + i * 2 + 1] / n
		for i in n: r.sway += absf(_held[first + i * 2 + 1] - r.cadence) / n
		r.grade = 2 if r.off < 0.045 else 1 if r.off < 0.09 else 0
		ratings.append(r)
	_held.clear()
	_second = 0.0


## The end of the ramp: on to the cool down.
func stop_test() -> String:
	if id != "ramp" or not testing(): return ""
	_judge()
	index = steps.size() - 1
	gone = 0.0
	return "step"


func _judge() -> void:
	var n := 600 if id == "ramp" else 12000
	var sum := 0.0
	var best := 0.0
	for i in _watts.size():
		sum += _watts[i] - (_watts[i - n] if i >= n else 0.0)
		if i >= n - 1: best = maxf(best, sum / n)
	if id == "twenty" and best == 0.0 and _watts.size() > n * 0.99: best = sum / _watts.size()
	result = roundi(best * (OF_MINUTE if id == "ramp" else OF_TWENTY))


func title() -> String:
	var s: Array = steps[index]
	var name: String = Lang.t("Step %d", s[0].to_int()) if s[0].begins_with("Step ") else Lang.t(s[0])
	if target() == 0: return name
	return "%s%s   %d W" % [name, " " + s[4] if s[4] != "" else "", target()]


func note(power: float) -> String:
	if testing():
		var time := "%d:%02d" % [ceili(left()) / 60, ceili(left()) % 60]
		if id == "ramp": return Lang.t("%s   ·   hold it as long as you can   ·   then %d W", [time, roundi(ftp * steps[index + 1][2] / 5.0) * 5]) if index + 2 < steps.size() else time
		var sum := 0.0
		for w in _watts: sum += w
		return Lang.t("%s   ·   mean so far %d W", [time, roundi(sum / maxf(_watts.size(), 1))])
	var off := power - target()
	var good := absf(off) <= maxf(0.06 * target(), 8.0)
	var hint := Lang.t("on target") if good else Lang.t("%d W more", roundi(-off)) if off < 0.0 else Lang.t("%d W less", roundi(off))
	var next := roundi(ftp * steps[index + 1][2] * _turned(index + 1) / 5.0) * 5 if index + 1 < steps.size() else 0
	var after: String = Lang.t("last one") if index + 1 >= steps.size() else Lang.t("then %s  %d W", [Lang.low(steps[index + 1][0]), next]) if next > 0 else Lang.t("then %s", Lang.low(steps[index + 1][0]))
	if target() == 0: hint = Lang.t("%d W", roundi(power))            # a free part: nothing is too much or too little
	if advice.is_valid():
		var now: String = advice.call(target()) if target() > 0 else ""
		var then: String = advice.call(next) if next > 0 else ""
		if now != "": hint += ", " + now
		if then != "": after += ", " + then
	var rpm := rpm_goal()
	if rpm != Vector2i.ZERO: hint = Lang.t("%d to %d rpm", [rpm.x, rpm.y]) + ("" if _rpm < 20.0 else "   " + Lang.t("on target" if _rpm >= rpm.x - 2 and _rpm <= rpm.y + 2 else "faster" if _rpm < rpm.x else "slower")) + ("" if good else ", " + hint)
	var pulse := pulse_goal()
	if pulse != Vector2i.ZERO: hint = Lang.t("pulse %d to %d", [pulse.x, pulse.y]) + ("" if _pulse > 0.0 else Lang.t(" (no heart rate sensor)"))
	if by_place: return "%s   ·   %s   ·   %s" % [Lang.t("%.1f km", (_metres / 1000.0)) if _metres > 950.0 else "%d m" % (ceili(maxf(_metres, 0.0) / 10.0) * 10), hint, after]
	return "%d:%02d   ·   %s   ·   %s" % [ceili(left()) / 60, ceili(left()) % 60, hint, after]

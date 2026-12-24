class_name Workout extends RefCounted
## Interval training from the rider's FTP. A step: name, seconds, share of the FTP at its beginning and end.

const LIST := {
	"easy": ["Easy spin · 30 min", "Loosens the legs, 55 to 65 %", [["Warm up", 300, .45, .60], ["Easy", 1200, .62, .62], ["Cool down", 300, .58, .42]]],
	"endurance": ["Endurance · 60 min", "One long steady hour at 65 to 75 %", [["Warm up", 480, .45, .65], ["Steady", 1200, .68, .68], ["A little more", 600, .75, .75], ["Steady", 1020, .68, .68], ["Cool down", 300, .60, .42]]],
	"sweetspot": ["Sweet spot 3 × 8 · 45 min", "Three times eight minutes at 90 %", [["Warm up", 480, .45, .75], [3, ["Sweet spot", 480, .90, .90], ["Easy", 180, .55, .55]], ["Cool down", 240, .55, .42]]],
	"threshold": ["Threshold 2 × 12 · 45 min", "Twice twelve minutes at your FTP", [["Warm up", 600, .45, .80], [2, ["Threshold", 720, 1.0, 1.0], ["Easy", 270, .50, .50]], ["Cool down", 120, .55, .42]]],
	"vo2": ["Hard 5 × 3 · 40 min", "Five times three minutes at 115 %", [["Warm up", 600, .45, .80], [5, ["Hard", 180, 1.15, 1.15], ["Easy", 150, .45, .45]], ["Cool down", 150, .55, .42]]],
	"short": ["Short 30/30 · 32 min", "Two rounds of ten times 30 seconds hard, 30 easy", [["Warm up", 480, .45, .80], [10, ["Go", 30, 1.25, 1.25], ["Easy", 30, .50, .50]], ["Easy", 240, .50, .50], [10, ["Go", 30, 1.25, 1.25], ["Easy", 30, .50, .50]]]],
	"climber": ["Pyramid · 38 min", "Up to 110 % and down again", [["Warm up", 480, .45, .75], ["1 minute", 60, 1.10, 1.10], ["Easy", 60, .5, .5], ["2 minutes", 120, 1.05, 1.05], ["Easy", 90, .5, .5], ["4 minutes", 240, 1.0, 1.0], ["Easy", 150, .5, .5], ["4 minutes", 240, 1.0, 1.0], ["Easy", 150, .5, .5], ["2 minutes", 120, 1.05, 1.05], ["Easy", 90, .5, .5], ["1 minute", 60, 1.10, 1.10], ["Cool down", 420, .55, .42]]],
	"ramp": ["FTP test, ramp · 25 min", "Every minute a little harder until you can no more", []],
	"twenty": ["FTP test, 20 minutes · 45 min", "Twenty minutes as hard as you can hold evenly", [["Warm up", 600, .45, .75], ["Opener", 60, 1.05, 1.05], ["Easy", 240, .50, .50], ["All you have", 1200, 0.0, 0.0], ["Cool down", 600, .50, .40]]],
}
const RAMP := 0.06                 # of the old FTP added every minute
const GIVEN_UP := 10.0             # seconds far below the target that end the ramp
const OF_MINUTE := 0.75            # FTP from the best minute of the ramp
const OF_TWENTY := 0.95            # and from the mean of the twenty minutes

var id := ""
var ftp := 200
var steps := []                    # [name, seconds, from, to, "2/3" or ""]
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
var hit := 0.0                     # seconds within the target


func _init(which := "", watts := 200) -> void:
	id = which if LIST.has(which) else ""
	ftp = watts
	if id == "":
		return
	if id == "ramp":
		steps.append(["Warm up", 300, .45, .50, ""])
		for k in 28: steps.append(["Step %d" % (k + 1), 60, .52 + RAMP * k, .52 + RAMP * k, ""])
		steps.append(["Cool down", 300, .45, .35, ""])
		total = 1500.0
		return
	for s: Array in LIST[id][2]:
		if s[0] is int:
			for k: int in s[0]:
				for one: Array in s.slice(1):
					steps.append(one + (["%d/%d" % [k + 1, s[0]]] if one == s[1] else [""]))
		else:
			steps.append(s + [""])
	for s: Array in steps:
		total += s[1]


func active() -> bool:
	return index < steps.size()


func target() -> int:
	if not active():
		return 0
	var s: Array = steps[index]
	return roundi(ftp * lerpf(s[2], s[3], gone / s[1]) / 5.0) * 5     # in steps of 5 W, so a trainer is not asked every second


func left() -> float:
	return steps[index][1] - gone if active() else 0.0


## Returns "step" when a new one begins, "tick" for each of the last three seconds, "end" after the last, else "".
func step(dt: float, power: float, cadence := 0.0) -> String:
	if not active():
		return ""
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


const WORDS := ["uneven", "steady", "very steady"]

## How the step went: {watts, off (mean distance from the target, a share), cadence, sway (rpm), grade 0 ... 2}.
func _rate() -> void:
	if hard(index) and _held.size() >= 40:
		var first := 10                       # the first five seconds are for changing the resistance
		var n := (_held.size() - first) / 2
		var goal := float(ftp * steps[index][2])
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
	if target() == 0: return s[0]
	return "%s%s   %d W" % [s[0], " " + s[4] if s[4] != "" else "", target()]


func note(power: float) -> String:
	if testing():
		var time := "%d:%02d" % [ceili(left()) / 60, ceili(left()) % 60]
		if id == "ramp": return "%s   ·   hold it as long as you can   ·   then %d W" % [time, roundi(ftp * steps[index + 1][2] / 5.0) * 5] if index + 2 < steps.size() else time
		var sum := 0.0
		for w in _watts: sum += w
		return "%s   ·   mean so far %d W" % [time, roundi(sum / maxf(_watts.size(), 1))]
	var off := power - target()
	var hint := "on target" if absf(off) <= maxf(0.06 * target(), 8.0) else "%d W more" % roundi(-off) if off < 0.0 else "%d W less" % roundi(off)
	var next := roundi(ftp * steps[index + 1][2] / 5.0) * 5 if index + 1 < steps.size() else 0
	var after: String = "then %s  %d W" % [steps[index + 1][0].to_lower(), next] if index + 1 < steps.size() else "last one"
	if advice.is_valid():
		var now: String = advice.call(target())
		var then: String = advice.call(next) if next > 0 else ""
		if now != "": hint += ", " + now
		if then != "": after += ", " + then
	return "%d:%02d   ·   %s   ·   %s" % [ceili(left()) / 60, ceili(left()) % 60, hint, after]

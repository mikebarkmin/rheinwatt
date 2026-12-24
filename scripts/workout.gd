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
}

var id := ""
var ftp := 200
var steps := []                    # [name, seconds, from, to, "2/3" or ""]
var index := 0
var gone := 0.0                    # seconds in this step
var elapsed := 0.0
var total := 0.0
var hit := 0.0                     # seconds within the target


func _init(which := "", watts := 200) -> void:
	id = which if LIST.has(which) else ""
	ftp = watts
	if id == "":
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
func step(dt: float, power: float) -> String:
	if not active():
		return ""
	if absf(power - target()) <= maxf(0.06 * target(), 8.0):
		hit += dt
	var before := ceili(left())
	gone += dt
	elapsed += dt
	if left() <= 0.0:
		gone = 0.0
		index += 1
		return "step" if active() else "end"
	return "tick" if ceili(left()) < before and ceili(left()) <= 3 else ""


func title() -> String:
	var s: Array = steps[index]
	return "%s%s   %d W" % [s[0], " " + s[4] if s[4] != "" else "", target()]


func note(power: float) -> String:
	var off := power - target()
	var hint := "on target" if absf(off) <= maxf(0.06 * target(), 8.0) else "%d W more" % roundi(-off) if off < 0.0 else "%d W less" % roundi(off)
	var after: String = "then %s  %d W" % [steps[index + 1][0].to_lower(), roundi(ftp * steps[index + 1][2] / 5.0) * 5] if index + 1 < steps.size() else "last one"
	return "%d:%02d   ·   %s   ·   %s" % [ceili(left()) / 60, ceili(left()) % 60, hint, after]

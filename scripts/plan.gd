class_name Plan extends RefCounted
## Training weeks for one rider: which days, how many hours, what for. Three weeks grow, the fourth is easy. The weeks follow from the
## settings alone, so nothing has to be stored but these. Kept in user://plan.cfg.

const FILE := "user://plan.cfg"
## goal -> [name, hard workouts in turn, what it is good for]
const GOALS := {
	"fitness": ["Get fitter", ["sweetspot", "vo2", "threshold", "short"], "a bit of everything, the FTP rises"],
	"endurance": ["Ride longer", ["sweetspot", "threshold", "force", "sweetspot"], "long steady rides, fewer hard ones"],
	"climbing": ["Climb better", ["threshold", "force", "climber", "vo2"], "long efforts near your FTP, and strong legs"],
}
const GROWS := [1.0, 1.08, 1.16, 0.6]
const CALM := {"easy": 30, "endurance": 60, "long": 90, "longer": 120}
const DAYS := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

var who := ""
var on := false
var goal := "fitness"
var hours := 3.0
var days := [1, 3, 5]               # 0 is Monday
var start := 0                      # the Monday of the week it began in
var begun := 0                      # and the day


func open(rider: String) -> void:
	who = rider
	var c := ConfigFile.new()
	c.load(FILE)
	on = c.get_value(who, "on", false)
	goal = c.get_value(who, "goal", "fitness")
	if not GOALS.has(goal): goal = "fitness"
	hours = c.get_value(who, "hours", 3.0)
	days = c.get_value(who, "days", [1, 3, 5])
	start = c.get_value(who, "start", 0)
	begun = c.get_value(who, "begun", 0)


func save() -> void:
	if who == "": return
	var c := ConfigFile.new()
	c.load(FILE)
	for k: String in ["on", "goal", "hours", "days", "start", "begun"]: c.set_value(who, k, get(k))
	c.save(FILE)


static func monday(day: int) -> int:
	return day - posmod(day + 3, 7)


## Switches it on from this week, or changes it: the weeks go on counting.
func begin(today: int) -> void:
	if not on or start == 0:
		start = monday(today)
		begun = today
	on = true
	save()


## A week, counted from the start: [{day, workout, minutes}], one for each training day.
func week(number: int) -> Array:
	var list := days.duplicate()
	list.sort()
	if list.is_empty() or number < 0: return []
	var easy := number % 4 == 3
	var n := list.size()
	var hard := (1 if n <= 2 else 2 if n <= 5 else 3) - (1 if goal == "endurance" and n > 2 else 0) - (1 if easy else 0)
	var big: int = 6 if list.has(6) else 5 if list.has(5) else list[-1]      # the long ride is for the weekend
	var picks := []                         # the days for hard ones, as far apart as can be
	while picks.size() < hard:
		var best := -1
		var far := -1.0
		for d: int in list:
			if d in picks or n > 1 and d == big: continue
			var gap := 9.0
			for p: int in picks + ([big] if n > 1 else []): gap = minf(gap, minf(absi(d - p), 7 - absi(d - p)) + (0.4 if p == big else 0.0))
			gap -= d * 0.01                     # early in the week, with fresh legs
			if gap > far:
				far = gap
				best = d
		if best < 0 or far < 1.9 and not picks.is_empty(): break          # not on two days running
		picks.append(best)
	picks.sort()
	var turn := number / 4 * 3 + number % 4
	var kinds: Array = GOALS[goal][1]
	var tests := picks.filter(func(d: int) -> bool: return start + number * 7 + d >= begun)
	if tests.is_empty(): tests = [-1]
	var out := []
	var left: float = hours * 60.0 * GROWS[number % 4]
	var calm := []
	for d: int in list:
		var what := ""
		if d in picks:
			what = kinds[(turn * maxi(hard, 1) + picks.find(d)) % kinds.size()]
			if number % 8 == 0 and d == tests[0]: what = "ramp"      # every eight weeks: how strong now?
			left -= Workout.LIST[what][0].get_slice(" · ", 1).to_int()
		else: calm.append(d)
		out.append({day = start + number * 7 + d, workout = what})
	if calm.has(big):                       # it may be the longest
		calm.erase(big)
		calm.push_front(big)
	for i in calm.size():
		var want := left / (calm.size() - i) * (1.35 if i == 0 and calm.size() > 1 else 1.0)
		if i == 0 and n > 1: want = minf(want, hours * 60.0 * GROWS[number % 4] * 0.5)      # but not most of the week
		var best := "easy"
		for k: String in CALM: if absf(CALM[k] - want) < absf(CALM[best] - want): best = k
		left -= CALM[best]
		for o: Dictionary in out: if o.day == start + number * 7 + calm[i]: o.workout = best
	for o: Dictionary in out: o.minutes = Workout.LIST[o.workout][0].get_slice(" · ", 1).to_int()
	return out


func number_of(day: int) -> int:
	return floori((day - start) / 7.0)


## What is planned for a day, {} for a day off.
func at(day: int) -> Dictionary:
	if on: for o: Dictionary in week(number_of(day)): if o.day == day: return o
	return {}


static func is_hard(workout: String) -> bool:
	return workout in Logbook.HARD_PLANS


## "done", "partly", "missed", "open" for a day of the plan.
static func state(o: Dictionary, book: Logbook, today: int) -> String:
	var minutes := 0.0
	var hit := false
	for r: Dictionary in book.rides:
		if Logbook.day_of(r.when) != o.day: continue
		minutes += r.seconds / 60.0
		if r.plan == o.workout or not is_hard(o.workout) or Logbook.was_hard(r): hit = true
	if hit and minutes >= o.minutes * 0.7: return "done"
	if minutes >= 15.0: return "partly"
	return "missed" if o.day < today else "open"


## A hard one of the last two days that did not happen, "" if there is none.
func owed(book: Logbook, today: int) -> String:
	for ago: int in [1, 2]:
		var o := at(today - ago)
		if not o.is_empty() and o.day >= begun and is_hard(o.workout) and number_of(today - ago) == number_of(today) and state(o, book, today) == "missed": return o.workout
	return ""


func next_after(today: int) -> Dictionary:
	for d in range(today + 1, today + 9):
		var o := at(d)
		if not o.is_empty(): return o
	return {}


static func day_name(day: int) -> String:
	return DAYS[posmod(day + 3, 7)]

class_name Plan extends RefCounted
## A training plan for one rider: what for, how many weeks, which days, how many hours. The weeks follow from these settings and from the
## logbook, so nothing of them is stored: what was missed, how the hard workouts went and what the watch recorded shape what comes next.
## Kept in user://plan.cfg. What the rules rest on, and how sure that is, stands in SCIENCE; the sources are in TRAINING.md.

const FILE := "user://plan.cfg"
## goal -> [name, hard workouts in turn for each phase, what it is good for]
const GOALS := {
	"fitness": ["Raise my FTP", {base = ["sweetspot", "threshold"], build = ["eights", "threshold"], peak = ["short", "eights"]}, "Long intervals at and just above your FTP, everything else easy"],
	"endurance": ["Ride a long distance", {base = ["sweetspot"], build = ["threshold", "sweetspot"], peak = ["sweetspot", "threshold"]}, "The long ride grows from week to week, with fewer hard ones"],
	"climbing": ["Climb better", {base = ["force", "sweetspot"], build = ["threshold", "eights"], peak = ["climber", "eights"]}, "Long efforts near your FTP, and strong legs"],
	"keep": ["Keep my form", {base = ["vo2", "threshold", "short", "sweetspot"]}, "Few hours, but the hard rides stay: that keeps what you have"],
}
const PHASES := {"base": "Base", "build": "Build", "peak": "Peak", "taper": "Taper"}
const SPANS := [0, 4, 6, 8, 12, 16, 20]      # weeks to choose from, 0: without an end
const CYCLE := 12                   # weeks after which a plan without an end begins with the base again
const GROWTH := 1.07                # of the minutes from one week to the next, up to the hours that the rider has
const LONGER := 1.10                # of the longest ride
const EASY := 0.6                   # of the minutes, every fourth week
const TAPER := [0.45, 0.6]          # of the minutes in the last week and the one before
const LITTLE := 0.35                # a week with less of its minutes than this does not count
const DAYS := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
const FEELINGS := {"": "as always", "fresh": "fresh", "tired": "tired", "ill": "ill"}
const STRENGTH := "Heavy strength training, 30 to 45 minutes: three or four exercises such as squats, leg press, step-ups and calf raises, three sets of 4 to 10 slow, heavy repetitions with two or three minutes of rest. Begin with light weights and learn the movements first, best with someone who knows them. Ride first, lift some hours later."
## [what the plan does, why, how sure that is, source]
const SCIENCE := [
	["Most of it is easy, two rides a week are hard", "Trained cyclists got as much from a mix with much easy and some threshold riding as from one with only easy and very hard rides. For recreational riders the first seemed a little better.", "well studied, small differences", "Rosenblat et al. 2025, 13 studies, 348 athletes"],
	["Long intervals just above the FTP", "Two sessions a week of 4 × 8 minutes for seven weeks brought recreational cyclists about 11 %, 4 × 4 and 4 × 16 minutes about half of that. The plan works its way up to them.", "one careful study with 35 riders", "Seiler et al. 2013"],
	["Short intervals 30/15 at the end", "Three rounds of thirteen times 30 seconds with 15 seconds of rest beat 5-minute intervals within three weeks, in very strong riders.", "small studies, elite riders", "Rønnestad et al. 2020"],
	["More minutes first, more watts later", "A workout that you held well comes back longer. One that was too hard stays the same with a little less power. The watts rise with the next FTP test.", "common practice, hardly tested by itself", ""],
	["Every fourth week is easier", "Coaches do it nearly everywhere, but nobody has shown which rhythm is best for endurance. In a comparison of two ways to order twelve weeks both groups gained the same.", "habit more than proof", "Almquist et al. 2022"],
	["Less, but still hard, before the goal", "41 to 60 % fewer minutes for up to three weeks, with the same intensity and as many days, makes you faster on the day.", "well studied", "Wang et al. 2023, 14 studies; Bosquet et al. 2007"],
	["The long ride grows by a tenth at most", "In 5,200 runners injuries became more frequent when one run was over 10 % longer than the longest of the last 30 days. Cycling is gentler, so this is careful.", "large study, but about running", "Schuster Brandt Frandsen et al. 2025"],
	["What was missed", "Two rides a week, or a third of the time, keep your endurance for up to 15 weeks if the hard rides stay hard. So a missed hard ride is moved and an easy one is let go. After two empty weeks the plan steps back.", "a review of small studies, open for athletes", "Spiering et al. 2021"],
	["How you feel counts", "How athletes said they felt showed training load more reliably than most measurements did. Sleep and pulse from the watch help a little on top: fewer people gain nothing.", "well studied", "Saw et al. 2016, 56 studies; Düking et al. 2021"],
	["Heavy strength training", "Once to three times a week it made cyclists more economical and better in time trials and rides to exhaustion, without a higher VO2max.", "17 studies, but low certainty", "Llanos-Lagos et al. 2026"],
	["The FTP is an estimate", "95 % of the best twenty minutes lie about 12 W above the power that eleven trained riders could really hold steadily. That is why the longer threshold workouts ask for 97 %.", "small studies that agree", "Lillo-Beviá et al. 2022; Inglis et al. 2020"],
]

var who := ""
var on := false
var goal := "fitness"
var hours := 3.0
var days := [1, 3, 5]               # 0 is Monday
var start := 0                      # the Monday of the week it began in
var begun := 0                      # and the day
var weeks := 0                      # how many, 0: without an end
var km := 100                       # for the long distance
var strength := false
var from := 0.0                     # minutes a week and the longest ride that the rider was used to when it began, 0: unknown
var reach := 0.0
var ftp_then := 0.0
var feel := ["", 0]                 # how the rider feels, and the day


func open(rider: String) -> void:
	who = rider
	var c := Keep.config(FILE)
	on = Keep.value(c, who, "on", false)
	goal = Keep.value(c, who, "goal", "fitness")
	if not GOALS.has(goal): goal = "fitness"
	hours = Keep.value(c, who, "hours", 3.0)
	days = Keep.value(c, who, "days", [1, 3, 5])
	start = Keep.value(c, who, "start", 0)
	begun = Keep.value(c, who, "begun", 0)
	weeks = Keep.value(c, who, "weeks", 0)
	km = Keep.value(c, who, "km", 100)
	strength = Keep.value(c, who, "strength", false)
	from = Keep.value(c, who, "from", 0.0)
	reach = Keep.value(c, who, "reach", 0.0)
	ftp_then = Keep.value(c, who, "ftp_then", 0.0)
	feel = Keep.value(c, who, "feel", ["", 0])
	if feel.size() != 2: feel = ["", 0]


func save() -> void:
	if who == "": return
	var c := Keep.config(FILE)
	for k: String in ["on", "goal", "hours", "days", "start", "begun", "weeks", "km", "strength", "from", "reach", "ftp_then", "feel"]: c.set_value(who, k, get(k))
	Keep.store_config(c, FILE)


static func monday(day: int) -> int:
	return day - posmod(day + 3, 7)


## Switches it on from this week, or changes it: the weeks go on counting.
func begin(today: int, book: Logbook = null, ftp := 0.0) -> void:
	if not on or start == 0:
		start = monday(today)
		begun = today
		ftp_then = ftp
		used_to(book, today)
	on = true
	save()


## What the rider has done in the four weeks before: the plan begins there.
func used_to(book: Logbook, today: int) -> void:
	from = 0.0
	reach = 0.0
	if book == null: return
	for r: Dictionary in book.rides:
		var ago := today - Logbook.day_of(r.when)
		if ago < 1 or ago > 28: continue
		from += r.seconds / 60.0 / 4.0
		if not r.has("sport") or Logbook.is_ride(r.sport): reach = maxf(reach, r.seconds / 60.0)


func feeling(today: int) -> String:
	return feel[0] if feel[1] == today else ""


## The day it is all for, 0 for a plan without an end.
func goal_day() -> int:
	return start + weeks * 7 - 7 + _big() if weeks > 0 and not days.is_empty() else 0


## The day of the long ride: at the weekend if it can be.
func _big() -> int:
	return 6 if days.has(6) else 5 if days.has(5) else days.max() if not days.is_empty() else 0


func over(today: int) -> bool:
	return weeks > 0 and today > goal_day()


## Which part of the plan a week belongs to: {phase, easy, left (weeks after it)}.
func part(number: int) -> Dictionary:
	if goal == "keep": return {phase = "base", easy = number % 4 == 3, left = 99}
	if weeks == 0:
		var i := number % CYCLE
		return {phase = "base" if i < 4 else "build" if i < 8 else "peak", easy = i % 4 == 3, left = 99}
	var last := 1 if weeks < 10 else 2
	var body := weeks - last
	if number >= body: return {phase = "taper", easy = false, left = weeks - 1 - number}
	var share := float(number) / body
	return {phase = "base" if share < 0.4 else "build" if share < 0.75 else "peak", easy = number % 4 == 3 and number < body - 1, left = weeks - 1 - number}


## Weeks that begin with an FTP test: the first, and after an easy one when the last test is long ago.
func _tests(count: int) -> Array:
	var out := [0]
	for n in range(1, count):
		if part(n - 1).easy and n - out[-1] >= 5 and part(n).left >= 3 and part(n).phase != "taper": out.append(n)
	return out


func number_of(day: int) -> int:
	return floori((day - start) / 7.0)


## A week, counted from the start: one entry for each training day, {day, workout, minutes} and maybe {strength, moved (from this day),
## given_up (moved to this day, or -1), goal}. Without a logbook it is the plan as it would be if all went well.
func week(number: int, book: Logbook = null, today := -1) -> Array:
	return all(number + 1, book, today)[number] if number >= 0 and not days.is_empty() and (weeks == 0 or number < weeks) else []


## The weeks from the first to number `count`. They have to be made one after the other, as each builds on what became of the ones before.
func all(count: int, book: Logbook = null, today := -1) -> Array:
	var out := []
	if weeks > 0: count = mini(count, weeks)
	var most := hours * 60.0
	var now := clampf(from, most * 0.6, most) if from > 0.0 else most         # minutes of a normal week
	var far := maxf(reach if reach > 0.0 else most * 0.35, 60.0)      # and of the longest ride
	var tests := _tests(count)
	var turn := {}                                    # phase -> hard workouts so far
	var rung := {}                                    # kind -> where it stands on its ladder, from today on
	var empty := 0
	var this := number_of(today) if today >= 0 else -1
	var done := _done(book)                           # day -> minutes of any sport
	if book: for r: Dictionary in book.rides: if today < 0 or today - Logbook.day_of(r.when) <= 30: if not r.has("sport") or Logbook.is_ride(r.sport): far = maxf(far, minf(r.seconds / 60.0, 360.0) / LONGER)
	for n in count:
		var p := part(n)
		if n > 0 and not p.easy and p.phase != "taper" and not out.is_empty():
			if empty == 0: now = minf(now * (1.0 if goal == "keep" else GROWTH), most)
			far *= LONGER if empty == 0 else 1.0
		var share: float = EASY if p.easy else TAPER[mini(p.left, 1)] if p.phase == "taper" else 1.0
		var list := _lay(n, p, now * share, far, tests.has(n), turn)
		# workouts of the past are what they were; from today on each hard one is a step up from the last
		for o: Dictionary in list:
			if o.has("kind"):
				if not rung.has(o.kind): rung[o.kind] = _rung(o.kind, book)
				var ladder: Array = Workout.LADDERS[o.kind]
				var at: int = clampi(rung[o.kind] - (1 if p.easy else 2 if p.phase == "taper" else 0), 0, ladder.size() - 1)
				while at > 0 and _length(ladder[at]) > maxf(45.0, now * 0.45): at -= 1
				o.workout = ladder[at]
				if (today < 0 or o.day >= today) and not p.easy and p.phase != "taper" and not (done.get(o.day, 0.0) >= 15.0): rung[o.kind] = mini(at + 1, ladder.size() - 1)
			if o.workout != "": o.minutes = _length(o.workout)
		_fill(list, now * share, far, p, n)
		if book and today >= 0:
			if n < this:
				var sum := 0.0
				for d in range(start + n * 7, start + n * 7 + 7): sum += done.get(d, 0.0)
				var asked := 0.0
				for o: Dictionary in list: if o.day >= begun: asked += o.minutes
				if asked > 0.0 and sum < asked * LITTLE:
					empty += 1
					if empty >= 2:                        # out of training: a step back
						now = maxf(now * 0.8, most * 0.5)
						far = maxf(far * 0.85, 60.0)
						for k: String in rung: rung[k] = maxi(rung[k] - 1, 0)
				else: empty = 0
			elif n == this:
				_mend(list, book, today)
				empty = 0
		out.append(list)
	return out


static func _length(workout: String) -> int:
	return Workout.entry(workout)[0].get_slice(" · ", 1).to_int()


func _done(book: Logbook) -> Dictionary:
	var out := {}
	if book:
		for r: Dictionary in book.rides:
			var d := Logbook.day_of(r.when)
			out[d] = out.get(d, 0.0) + r.seconds / 60.0
	return out


## Which days are hard, and with what kind of workout.
func _lay(n: int, p: Dictionary, minutes: float, _far: float, test: bool, turn: Dictionary) -> Array:
	var list := days.duplicate()
	list.sort()
	var many := list.size()
	var hard := 1 if many <= 2 else 2
	if many >= 6 and hours >= 8.0 and p.phase in ["build", "peak"] and goal != "keep": hard = 3
	if goal == "endurance" and many > 2: hard -= 1
	if p.easy: hard = 0 if many == 1 else maxi(hard - 1, 1)
	var last: bool = weeks > 0 and p.left == 0 and p.phase == "taper"
	if last: hard = mini(hard, 1 if many > 1 else 0)
	var big := _big()
	var picks := []                         # the days for hard ones, as far apart as can be
	while picks.size() < hard:
		var best := -1
		var most := -1.0
		for d: int in list:
			if d in picks or many > 1 and d == big: continue
			if last and big - d < 2: continue          # fresh legs for the goal
			var gap := 9.0
			for x: int in picks + ([big] if many > 1 else []): gap = minf(gap, minf(absi(d - x), 7 - absi(d - x)) + (0.4 if x == big else 0.0))
			gap -= d * 0.01                     # early in the week
			if gap > most:
				most = gap
				best = d
		if best < 0 or most < 1.9 and not picks.is_empty(): break          # not on two days running
		picks.append(best)
	picks.sort()
	var kinds: Array = GOALS[goal][1].get(p.phase if p.phase != "taper" else "peak", GOALS[goal][1].base)
	var tested := false
	var out := []
	for d: int in list:
		var o := {day = start + n * 7 + d, workout = "", big = d == big and many > 1}
		if d in picks:
			var at: int = turn.get(p.phase, 0)
			o.kind = kinds[at % kinds.size()]
			turn[p.phase] = at + 1
			if test and not tested and o.day >= begun:             # how strong now?
				tested = true
				o.erase("kind")
				o.workout = "ramp"
			if strength and not last and out.filter(func(x: Dictionary) -> bool: return x.has("strength")).size() < (2 if p.phase in ["base", "build"] and not p.easy else 1): o.strength = true
		if last and o.day == goal_day():
			if goal == "endurance":
				o.goal = true
				o.workout = Workout.LENGTH + "%d" % clampi(roundi(ride_time() / 5.0) * 5, 60, 360)
			elif goal != "keep" and many > 1:
				o.goal = true
				o.workout = "ramp"
				o.erase("kind")
		out.append(o)
	if minutes <= 0.0: return []
	return out


## The easy rides share what is left of the week, the long one gets the most.
func _fill(list: Array, minutes: float, far: float, p: Dictionary, _n: int) -> void:
	var left := minutes
	var long := 120.0
	var calm := []
	for o: Dictionary in list:
		if o.workout == "": calm.append(o)
		elif not o.has("goal"): left -= o.minutes
	calm.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.big and not b.big)
	for i in calm.size():
		var o: Dictionary = calm[i]
		var want := left / (calm.size() - i)
		if o.big:
			var most := maxf(minutes * (0.62 if goal == "endurance" else 0.5), 45.0)
			want = minf(minf(want * (2.4 if goal == "endurance" else 1.5), most), far * (0.7 if p.easy or p.phase == "taper" else 1.0))
		else: want = minf(want, minf(120.0, long))
		var m := clampi(roundi(want / 5.0) * 5, 30, 360)
		if p.phase == "taper" and p.left == 0 and not o.big: m = mini(m, 45)
		left -= m
		if o.big: long = m * 0.8                       # the others stay shorter
		o.workout = Workout.LENGTH + "%d" % m if m > 30 else "easy"
		o.minutes = m


## Where the rider stands with a kind of workout: one that went well leads to the next, a struggle keeps it.
func _rung(kind: String, book: Logbook) -> int:
	var ladder: Array = Workout.LADDERS[kind]
	var at := 1 if hours >= 7.0 and ladder.size() > 3 else 0
	if book == null: return at
	var before := 0
	for r: Dictionary in book.rides:
		var i := ladder.find(r.get("did", ""))
		if i < 0 or not r.real or r.get("went", 0.0) <= 0.0: continue
		var d := Logbook.day_of(r.when)
		at = mini(i + 1, ladder.size() - 1) if r.went >= 0.95 and r.plan == r.did and r.get("ease", 1.0) >= 0.93 else i
		before = d
	if before > 0:
		var last: Dictionary = book.rides[-1]
		var weeks_ago := (Logbook.day_of(last.when) - before) / 7
		if weeks_ago >= 8: at -= 1                      # long ago
		if weeks_ago >= 16: at -= 1
	return maxi(at, 0)


## The week that is running. A hard ride that was missed moves to a later day with an easy one, if two days lie between it and the other
## hard ones; so does the long ride. Easy ones are let go. After a long break a test comes first.
func _mend(list: Array, book: Logbook, today: int) -> void:
	var hard_days := []
	for r: Dictionary in book.rides: if Logbook.was_hard(r): hard_days.append(Logbook.day_of(r.when))
	var open := list.filter(func(o: Dictionary) -> bool: return o.day >= today and state(o, book, today) != "done" and not o.has("goal"))
	for m: Dictionary in list:
		if m.day >= today or m.day < begun or m.has("goal") or state(m, book, today) in ["done", "open"]: continue
		var is_big: bool = m.big and not is_hard(m.workout)
		if not is_big and not is_hard(m.workout): continue
		m.given_up = -1
		for o: Dictionary in open:
			if is_hard(o.workout) or o.has("moved") or o.big: continue
			var near := false
			if not is_big:
				for d: int in hard_days: if absi(d - o.day) < 2: near = true
				for x: Dictionary in list: if x != o and x.day >= today and is_hard(x.workout) and absi(x.day - o.day) < 2: near = true
			if near: continue
			o.workout = m.workout
			o.minutes = m.minutes
			o.moved = m.day
			m.given_up = o.day
			break
	var back := _back(book, today)
	if back > 0 and today - back >= 4:
		for o: Dictionary in open:
			if is_hard(o.workout) and o.day - back >= 5:
				if o.workout != "ramp": o.workout = "ramp"
				o.minutes = _length("ramp")
				o.back = true
				break


## The day of the first training after three weeks or more without any, if that was in the last three weeks and no test came since. 0 otherwise.
static func _back(book: Logbook, today: int) -> int:
	var before := 0
	var out := 0
	for r: Dictionary in book.rides:
		if r.seconds < 600: continue
		var d := Logbook.day_of(r.when)
		if before > 0 and d - before >= 21: out = d
		if r.plan in ["ramp", "twenty"]: out = 0
		before = d
	return out if today - out <= 21 else 0


## What is planned for a day, {} for a day off.
func at(day: int, book: Logbook = null, today := -1) -> Dictionary:
	if on and not over(day): for o: Dictionary in week(number_of(day), book, today): if o.day == day: return o
	return {}


static func is_hard(workout: String) -> bool:
	return Workout.family(workout) in Logbook.HARD_PLANS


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


## Strength training that the watch has recorded on that day.
static func lifted(day: int, book: Logbook) -> bool:
	return book.rides.any(func(r: Dictionary) -> bool: return "strength" in str(r.get("sport", "")).to_lower() and Logbook.day_of(r.when) == day)


## [done, planned] training days until today.
func score(book: Logbook, today: int) -> Array:
	var out := [0, 0]
	var count := number_of(today) + 1
	if weeks > 0: count = mini(count, weeks)
	for list: Array in all(count, book, today):
		for o: Dictionary in list:
			if o.day < begun or o.day > today: continue
			var s := state(o, book, today)
			if o.day == today and s != "done": continue
			out[1] += 1
			if s == "done": out[0] += 1
	return out


func next_after(today: int, book: Logbook = null) -> Dictionary:
	for d in range(today + 1, today + 9):
		var o := at(d, book, today)
		if not o.is_empty(): return o
	return {}


## Minutes for the distance, at the rider's own pace on long rides.
func ride_time(book: Logbook = null) -> float:
	var way := 0.0
	var time := 0.0
	if book:
		for r: Dictionary in book.rides:
			if r.seconds > 2700 and r.metres > 10000.0 and (not r.has("sport") or Logbook.is_ride(r.sport)):
				way += r.metres
				time += r.seconds
	return km / clampf(way / time * 3.6 if time > 0.0 else 25.0, 15.0, 38.0) * 60.0


static func day_name(day: int) -> String:
	return DAYS[posmod(day + 3, 7)]

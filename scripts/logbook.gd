class_name Logbook extends RefCounted
## All rides of one rider in short: time, distance, training load and best efforts. Kept in user://logbook, one file for each rider.
## Load: 100 is one hour at the FTP (the square of the intensity, times the hours). Rides with simulated power count as time and
## distance only. Workouts of other kinds come from Polar, see polar.gd: they have a `sport` and an estimated load.

const FOLDER := "user://logbook"
const WINDOWS := {5: "5 s", 60: "1 min", 300: "5 min", 1200: "20 min"}
const HARD := 0.86                 # intensity from which a ride was hard; so was one with a hard workout
const HARD_PLANS := ["sweetspot", "threshold", "vo2", "short", "climber", "ramp", "twenty", "force", "eights", "tour-brisk", "tour-hard"]

var who := ""
var title := ""                     # how the rider is called now, if not like that
var rides: Array = []              # dictionaries as made by digest(), oldest first
var asked_old := false             # older rides without a name were taken over


static func file_of(rider: String) -> String:
	return "%s/%s.dat" % [FOLDER, rider.md5_text()]


func open(rider: String) -> void:
	who = rider
	rides = []
	asked_old = false
	var data := Keep.data(file_of(rider))
	if data.get("rides") is Array:
		rides = data.rides.filter(_whole)
		asked_old = Keep.fit(data.get("asked_old"), false)


## Everything that the pages count on is there; what an older version did not know yet is added.
static func _whole(r: Variant) -> bool:
	if r is not Dictionary or r.get("when") is not int and r.get("when") is not float: return false
	const USUAL := {seconds = 0, metres = 0.0, climb = 0.0, even = 0.0, ftp = 200.0, real = false, plan = "", load = 0.0, best = {}, beat = 0.0, drift = 0.0}
	for k: String in USUAL:
		if not r.has(k) or typeof(r[k]) != typeof(USUAL[k]): r[k] = Keep.fit(r.get(k), USUAL[k])
	return true


func save() -> void:
	Keep.store_data(file_of(who), {rides = rides, asked_old = asked_old})


## Best mean power over each window that the ride was long enough for.
static func bests(power: PackedFloat32Array) -> Dictionary:
	var sums := PackedFloat64Array([0.0])
	for p in power: sums.append(sums[-1] + p)
	var out := {}
	for w: int in WINDOWS:
		var top := 0.0
		for i in range(w, sums.size()): top = maxf(top, (sums[i] - sums[i - w]) / w)
		if power.size() >= w: out[w] = top
	return out


## Power that would have been as hard if held evenly: 30 s means, fourth power.
static func even_power(power: PackedFloat32Array) -> float:
	var sum := 0.0
	var deep := 0.0
	var n := 0
	for i in power.size():
		sum += power[i] - (power[i - 30] if i >= 30 else 0.0)
		if i >= 29:
			deep += pow(sum / 30.0, 4.0)
			n += 1
	return pow(deep / n, 0.25) if n > 0 else 0.0


## points as Recorder keeps them: [second, metres, watts, cadence, heart, ...].
static func digest(points: Array, when: int, ftp: float, real: bool, plan := "") -> Dictionary:
	var power := PackedFloat32Array()
	var climb := 0.0
	var high := NAN
	for p: Array in points:
		power.append(p[2])
		if is_nan(high): high = p[7]
		elif p[7] > high + 1.0 or p[7] < high - 1.0:           # hills, not the ripple of the road
			climb += maxf(p[7] - high, 0.0)
			high = p[7]
	var even := even_power(power)
	var heart := heart_work(points, ftp) if real else [0.0, 0.0]
	var hard := even / maxf(ftp, 1.0)
	return {when = when, seconds = points.size(), metres = float(points[-1][1]) if not points.is_empty() else 0.0, climb = climb, even = even,
		ftp = ftp, real = real, plan = plan, load = hard * hard * points.size() / 36.0 if real else 0.0, best = bests(power) if real else {}, beat = heart[0], drift = heart[1]}


func add(ride: Dictionary) -> void:
	var at := rides.size()
	while at > 0 and rides[at - 1].when > ride.when: at -= 1
	if at > 0 and rides[at - 1].when == ride.when: rides[at - 1] = ride
	else: rides.insert(at, ride)
	save()


## A workout from elsewhere. False if it is known, or if it is a ride of the game that the watch has recorded as well.
func add_workout(w: Dictionary) -> bool:
	if w.is_empty(): return false
	for r: Dictionary in rides:
		if r.has("polar"):
			if r.polar == w.polar or r.when == w.when: return false
			continue
		var both: float = minf(r.when + r.seconds, w.when + w.seconds) - maxf(r.when, w.when)
		if both > 0.5 * minf(r.seconds, w.seconds):
			if not r.real and r.load == 0.0:          # simulated power, but a real pulse
				r.load = w.load
				save()
			return false
	add(w)
	return true


func record(window: int) -> float:
	var top := 0.0
	for r: Dictionary in rides: top = maxf(top, r.best.get(window, 0.0))
	return top


## [watts, unix time] of the record, since a moment.
func record_since(window: int, since: int) -> Array:
	var out := [0.0, 0]
	for r: Dictionary in rides:
		if r.when >= since and r.best.get(window, 0.0) > out[0]: out = [r.best[window], r.when]
	return out


# --- days. A day is counted in local time.

static func day_of(unix: int) -> int:
	return floori((unix + int(Time.get_time_zone_from_system().bias) * 60) / 86400.0)


## Mean load a day over about so many days, recent ones count more.
func shape(days: int, today: int) -> float:
	var sum := 0.0
	for r: Dictionary in rides:
		var ago := today - day_of(r.when)
		if ago >= 0 and ago < days * 5: sum += r.load * exp(-float(ago) / days)
	return sum * (1.0 - exp(-1.0 / days))


## The last weeks, oldest first: {start (day), load, seconds, metres}. Weeks begin on Monday.
func weeks(count: int, today: int) -> Array:
	var monday := today - posmod(today + 3, 7)          # day 0 was a Thursday
	var out := []
	for i in count: out.append({start = monday - 7 * (count - 1 - i), load = 0.0, seconds = 0, metres = 0.0, rides = 0, load_other = 0.0, seconds_other = 0, others = 0})
	for r: Dictionary in rides:
		var i := floori((day_of(r.when) - out[0].start) / 7.0)
		if i >= 0 and i < count:
			var other: bool = r.has("sport") and not is_ride(r.sport)
			out[i]["load_other" if other else "load"] += r.load
			out[i]["seconds_other" if other else "seconds"] += r.seconds
			out[i]["others" if other else "rides"] += 1
			if not other: out[i].metres += r.metres
	return out


static func is_ride(sport: String) -> bool:
	return "cycl" in sport.to_lower() or "bik" in sport.to_lower()


static func was_hard(r: Dictionary) -> bool:
	if r.has("sport"): return r.seconds > 900 and r.load / r.seconds * 3600.0 > 72.0
	return r.real and r.seconds > 900 and (Workout.family(r.plan) in HARD_PLANS or r.even / maxf(r.ftp, 1.0) > HARD)


## How hard to set a workout, as a share of the plan, from how it went before: a little more after a good one, less after a
## struggle. A new FTP begins at 1 again.
func level(plan: String, ftp: float) -> float:
	var l := 1.0
	for r: Dictionary in rides:
		if r.get("did", "") != plan or not r.real or r.get("went", 0.0) <= 0.0: continue
		if absf(r.ftp - ftp) > ftp * 0.02:
			l = 1.0
			continue
		l = r.get("ease", 1.0)
		if r.went < 0.93: l -= 0.04
		elif r.plan == plan and r.went >= 0.97 and r.get("turned", 0) >= 0: l += 0.02
	return snappedf(clampf(l, 0.85, 1.12), 0.01)


## What would do good today: [workout, title, why]. Simple rules: not hard on two days running, and rest after a lot.
## night: how restful it was, 1 (very poor) to 6 (very good), 0 if unknown.
func advice(today: int, night := 0, plan_of: Plan = null) -> Array:
	var real := rides.filter(func(r: Dictionary) -> bool: return (r.real or r.load > 0.0) and r.seconds > 600)
	var what := "rode"
	var now := 0.0
	var since_ride := 9999
	var since_hard := 9999
	var since_test := 9999
	var hard_before := 0
	for r: Dictionary in real:
		var ago := today - day_of(r.when)
		if ago < 0: continue
		since_ride = mini(since_ride, ago)
		if ago == 0: now += r.load
		if was_hard(r):
			if ago <= since_hard: what = str(r.sport) if r.has("sport") else ""
			since_hard = mini(since_hard, ago)
			hard_before += 1
		if r.plan in ["ramp", "twenty"]: since_test = mini(since_test, ago)
	if now >= 40.0: return ["", "That was today's training", Lang.t("Load %d so far. Your legs get stronger while you rest; an easy spin is fine too.", roundi(now))]
	var feel := plan_of.feeling(today) if plan_of else ""
	if feel == "ill": return ["", "Get well first", "No training with a fever or a cough. Begin again gently when you have felt well for a day or two, and ask a doctor if you are not sure."]
	if plan_of and plan_of.on: return _planned(today, night, plan_of, since_hard)
	if real.filter(func(r: Dictionary) -> bool: return r.real).size() < 2 and since_hard > 1: return ["easy", "An easy start", "A few relaxed rides first, then the FTP test. All targets follow from it."]
	var tired := shape(7, today)
	var fit := shape(42, today)
	if tired > 25.0 and tired > fit * 1.5: return ["easy", "Easy today", "The last days were a lot more than you are used to."]
	if since_hard <= 1: return ["endurance", "Steady and long", (Lang.t("You rode hard today.") if since_hard == 0 else Lang.t("You rode hard yesterday.")) + Lang.t(" Today a pace at which you could talk.") if what == "" else (Lang.t("You did hard %s today.", Lang.low(what)) if since_hard == 0 else Lang.t("You did hard %s yesterday.", Lang.low(what))) + Lang.t(" Today a pace at which you could talk.")]
	if feel == "tired": return ["easy", "Easy today", "You feel tired, and that is a good reason."]
	if night in [1, 2] and feel != "fresh": return ["easy", "Easy today", Lang.t("Your night was %s, says Polar. Hard training does more good after a better one.", Polar.NIGHTS[night])]
	if since_test > 42: return ["ramp", "Time for an FTP test", Lang.t("The last one was %d weeks ago. It takes about 25 minutes.", since_test / 7) if since_test < 5000 else "You have not done one yet. It takes about 25 minutes, and all targets follow from it."]
	if since_ride > 10: return ["easy", "Welcome back", Lang.t("After %d days off, begin gently.", since_ride)]
	var plan: String = ["sweetspot", "vo2", "threshold", "short"][hard_before % 4]
	return [plan, "Ready for something hard", "%s: %s." % [Lang.t(Workout.name_of(plan)), Lang.on(Workout.LIST[plan][1])]]


## The same with a plan: that comes first, unless the body says otherwise.
func _planned(today: int, night: int, plan_of: Plan, since_hard: int) -> Array:
	if plan_of.over(today): return ["", "Your plan is finished", Lang.t("%d of %d training days done. Rest for a few days, then choose the next goal.", plan_of.score(self, today))]
	var o := plan_of.at(today, self, today)
	var next := plan_of.next_after(today, self)
	var then := "" if next.is_empty() else Lang.t("Next: %s, %s.", [Plan.day_name(next.day), Workout.name_of(next.workout)])
	if o.is_empty(): return ["", "A day off", Lang.t("Rest is part of the plan. ") + then]
	if Plan.state(o, self, today) == "done": return ["", "Done for today", then]
	if o.has("goal") and plan_of.goal == "endurance": return [o.workout, Lang.t("Today is the day: %d km", plan_of.km), "Begin easier than feels right, and eat and drink from the first half hour on."]
	var what: String = o.workout
	var n := plan_of.number_of(today)
	var why := Lang.t("Week %d of your plan, an easy one. " if plan_of.part(n).easy else "Week %d of your plan. ", n + 1)
	if o.has("moved"): why = Lang.t("Moved here from %s. ", Plan.day_name(o.moved))
	if o.has("back"): why = Lang.t("After your break a test first, so that the targets fit again. ")
	why += then
	var feel := plan_of.feeling(today)
	if Plan.is_hard(what):
		if feel == "tired": return ["easy", Lang.t("Easy instead of %s", Workout.name_of(what)), Lang.t("You feel tired, and that is a good reason. ") + then]
		if shape(7, today) > 25.0 and shape(7, today) > shape(42, today) * 1.5: return ["easy", Lang.t("Easy instead of %s", Workout.name_of(what)), Lang.t("The last days were a lot more than you are used to.") + " " + then]
		if since_hard <= 1: return [Workout.LENGTH + "45", Lang.t("Steady instead of %s", Workout.name_of(what)), (Lang.t("You rode hard today.") if since_hard == 0 else Lang.t("You rode hard yesterday.")) + " " + then]
		if night in [1, 2] and feel != "fresh": return ["easy", Lang.t("Easy instead of %s", Workout.name_of(what)), Lang.t("Your night was %s, says Polar. %s", [Polar.NIGHTS[night], then])]
	elif feel == "tired" and o.minutes > 45: return ["easy", "A short one today", Lang.t("You feel tired, and that is a good reason. ") + then]
	return [what, Lang.t("Planned for today: %s", Workout.name_of(what)), why]


## Watts for each heartbeat in steady riding: [now (4 weeks), the 8 weeks before], 0 where nothing is known.
func beat_trend(today: int) -> Array:
	var out := [0.0, 0.0]
	var n := [0, 0]
	for r: Dictionary in rides:
		var ago := today - day_of(r.when)
		if r.get("beat", 0.0) <= 0.0 or ago < 0 or ago >= 84: continue
		var k := 0 if ago < 28 else 1
		out[k] += r.beat
		n[k] += 1
	for k in 2: out[k] = out[k] / n[k] if n[k] > 0 else 0.0
	return out


## [watts for each heartbeat, how much less of it in the second half], from the steady minutes after the first eight.
static func heart_work(points: Array, ftp: float) -> Array:
	var good := points.slice(480).filter(func(p: Array) -> bool: return p[4] > 60 and p[2] > ftp * 0.45 and p[2] < ftp * 0.85)
	if good.size() < 480: return [0.0, 0.0]
	var half := good.size() / 2
	var sum := [0.0, 0.0, 0.0, 0.0]
	for i in good.size():
		var k := 0 if i < half else 2
		sum[k] += good[i][2]
		sum[k + 1] += good[i][4]
	return [(sum[0] + sum[2]) / (sum[1] + sum[3]), 1.0 - sum[2] / sum[3] / (sum[0] / sum[1]) if good.size() >= 1200 else 0.0]


## The saved file of a ride, "" if it is gone or came from a watch.
static func file_for(ride: Dictionary) -> String:
	if ride.has("sport"): return ""
	if ride.has("file") and FileAccess.file_exists("user://rides/" + ride.file): return ride.file
	if DirAccess.dir_exists_absolute("user://rides"):
		for off: int in [0, 3600]:          # first the exact time; an hour off is a ride from the other half of the year, see when_of()
			for f in DirAccess.get_files_at("user://rides"): if f.get_extension() == "csv" and absi(absi(when_of(f) - int(ride.when)) - off) <= 2: return f
	return ""


## When a ride began on the clock on the wall. Its file knows; otherwise as if summer or winter time had been the same as now.
static func wall_clock(ride: Dictionary) -> Dictionary:
	var file: String = str(ride.get("file", "")).get_basename()
	if file.match("????-??-??T??-??-??*"):
		var t := Time.get_datetime_dict_from_datetime_string(file.left(10) + "T" + file.substr(11, 8).replace("-", ":"), false)
		if not t.is_empty() and t.year > 2000: return t
	return Time.get_datetime_dict_from_unix_time(int(ride.when) + int(Time.get_time_zone_from_system().bias) * 60)


# --- rides from before there was a logbook

## The CSV files that nobody's logbook knows yet. A file only tells the time on the wall, which is an hour off in the other half of the year.
static func nameless() -> PackedStringArray:
	var known := {}
	for f in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		if f.get_extension() != "dat": continue
		var book: Variant = Keep.data(FOLDER + "/" + f).get("rides")
		if book is Array:
			for r: Dictionary in book.filter(_whole):
				known[str(r.get("file", ""))] = true
				for off: int in [-3600, 0, 3600]: for k in range(-2, 3): known[int(r.when) + off + k] = true
	var out := PackedStringArray()
	for f in DirAccess.get_files_at("user://rides") if DirAccess.dir_exists_absolute("user://rides") else PackedStringArray():
		if f.get_extension() == "csv" and not known.has(f) and not known.has(when_of(f)): out.append(f)
	return out


static func when_of(file: String) -> int:
	var t := file.get_basename()                         # 2026-12-01T18-30-05, local time
	if not t.match("????-??-??T??-??-??*"): return 0
	return int(Time.get_unix_time_from_datetime_string(t.get_slice("T", 0) + "T" + t.get_slice("T", 1).replace("-", ":"))) - int(Time.get_time_zone_from_system().bias) * 60


## The rows of a saved ride, as Recorder keeps them.
static func read(file: String) -> Array:
	var out := []
	for l in FileAccess.get_file_as_string("user://rides/" + file).split("\n").slice(1):
		var c := l.split(",")
		if c.size() >= 10: out.append([c[0].to_int(), c[1].to_float(), c[2].to_int(), c[3].to_int(), c[4].to_int(), c[5].to_float() / 3.6, c[6].to_float() / 100.0, c[7].to_float(), c[8].to_float(), c[9].to_float()])
	return out


## Simulated power stands still for minutes on end; nobody's legs do that.
static func looks_real(points: Array) -> bool:
	var same := 0
	for i in range(1, points.size()):
		if points[i][2] == points[i - 1][2]: same += 1
	return same < points.size() * 0.7


func take(files: PackedStringArray, ftp: float, explorer: Explorer) -> int:
	var n := 0
	for f in files:
		var points := read(f)
		if points.size() < 10: continue
		add(digest(points, when_of(f), ftp, looks_real(points)))
		if explorer: explorer.follow(points)
		n += 1
	asked_old = true
	save()
	return n

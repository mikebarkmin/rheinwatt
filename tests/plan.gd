extends SceneTree
## The training plan: many riders, goals and weeks, and what happens when life comes between. Run:  godot --headless --path . -s tests/plan.gd

const MON := 20003                    # a Monday
var failed := 0


func _init() -> void:
	_run()
	print("ALL PLAN CHECKS PASSED" if failed == 0 else "SOMETHING FAILED")
	quit(mini(failed, 1))


func _check(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: failed += 1


func _book() -> Logbook:
	var b := Logbook.new()
	b.who = ""
	return b


func _noon(day: int) -> int:
	return day * 86400 + 43200 - int(Time.get_time_zone_from_system().bias) * 60


func _ride(b: Logbook, day: int, minutes: float, plan := "", went := 0.0, sport := "") -> void:
	var r := {when = _noon(day), seconds = int(minutes * 60), metres = minutes * 450.0, climb = 0.0, even = 150.0, ftp = 200.0, real = sport == "", plan = plan, did = plan, load = minutes * 0.8, best = {}, went = went, ease = 1.0, turned = 0}
	if sport != "": r.sport = sport
	b.rides.append(r)
	b.rides.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.when < y.when)


func _plan(goal: String, weeks: int, hours: float, days: Array) -> Plan:
	var p := Plan.new()
	p.goal = goal
	p.weeks = weeks
	p.hours = hours
	p.days = days
	p.begin(MON)
	return p


func _says(week: Array) -> String:
	return ", ".join(week.map(func(o: Dictionary) -> String: return "%s %s%s" % [Plan.day_name(o.day).left(2), o.workout if o.workout.begins_with("ride") else "%s %d" % [o.workout, o.minutes], "*" if o.has("goal") else ""]))


func _sum(week: Array) -> int:
	return week.reduce(func(a: int, o: Dictionary) -> int: return a + (o.minutes if not o.has("goal") else 0), 0)


func _hard(week: Array) -> Array:
	return week.filter(func(o: Dictionary) -> bool: return Plan.is_hard(o.workout))


func _run() -> void:
	_check(Plan.monday(MON) == MON, "the test begins on a Monday")
	# every kind of workout
	var bad := []
	for kind: String in Workout.LADDERS:
		var before := 0.0
		for id: String in Workout.LADDERS[kind]:
			var w := Workout.new(id, 200)
			if not w.active() or absf(w.total / 60.0 - Workout.entry(id)[0].get_slice(" · ", 1).to_int()) > 1.0: bad.append(id)
			var work := 0.0
			for s: Array in w.steps: if s[2] >= 0.8 and s[2] == s[3]: work += s[1] * s[2]
			if work < before * 0.8: bad.append("%s is less than the one before" % id)
			before = work
	for m: int in [20, 45, 60, 75, 125, 240, 360]: if absf(Workout.new("ride+%d" % m, 200).total - m * 60.0) > 1.0: bad.append(m)
	_check(bad.is_empty(), "each step of a ladder is a workout of the length it says, and asks for more %s" % [bad])
	# all kinds of plans
	bad = []
	var seen := 0
	for goal: String in Plan.GOALS:
		for days: Array in [[2], [1, 3], [1, 3, 5], [0, 2, 4, 6], [1, 2, 3, 5, 6], [0, 1, 2, 3, 4, 5, 6]]:
			for hours: float in [1.0, 3.0, 5.0, 9.0, 14.0]:
				for weeks: int in Plan.SPANS:
					var p := _plan(goal, weeks, hours, days)
					var name := "%s %s %.0f h %d weeks" % [goal, days, hours, weeks]
					var all := p.all(weeks if weeks > 0 else 16)
					var last := -9
					var before := 0
					for n in all.size():
						seen += 1
						if all[n].size() != days.size(): bad.append(name + ": days")
						for o: Dictionary in all[n]:
							if Workout.entry(o.workout).is_empty() or o.minutes < 20: bad.append("%s: week %d %s" % [name, n, o])
							if Plan.is_hard(o.workout):
								if o.day - last < 2 and not o.has("goal"): bad.append(name + ": two hard days running in week %d" % n)
								last = o.day
						if _hard(all[n]).size() > 3: bad.append(name + ": too many hard ones")
						if p.part(n).easy and days.size() > 1 and hours >= 3.0 and _sum(all[n]) >= before: bad.append(name + ": week %d is not easier" % n)
						before = _sum(all[n])
						if hours >= 3.0 and days.size() >= 3 and _sum(all[n]) > maxf(hours * 60.0 * 1.2 + 15.0, days.size() * 33.0 + 60.0): bad.append("%s: week %d has %d min" % [name, n, _sum(all[n])])
					if weeks > 0 and goal != "keep" and days.size() > 1 and all[-1].filter(func(o: Dictionary) -> bool: return o.has("goal")).size() != 1: bad.append(name + ": no goal")
	_check(bad.is_empty(), "%d weeks of all kinds of plans make sense %s" % [seen, bad.slice(0, 6)])
	var p := _plan("fitness", 12, 5.0, [1, 3, 5, 6])
	for n in 12: print("      %2d %-5s %3d min  %s" % [n + 1, p.part(n).phase, _sum(p.week(n)), _says(p.week(n))])
	_check(_sum(p.week(11)) < _sum(p.week(9)) * 0.62 and _hard(p.week(11)).size() >= 1, "fewer minutes before the goal, but still hard")
	_check(p.week(0).any(func(o: Dictionary) -> bool: return o.workout == "ramp") and p.week(11)[-1].workout == "ramp", "a test at the beginning and on the last day")
	p = _plan("endurance", 12, 6.0, [1, 3, 6])
	p.km = 120
	for n in 12: print("      %2d %-5s %3d min  %s" % [n + 1, p.part(n).phase, _sum(p.week(n)), _says(p.week(n))])
	var long := p.all(10).map(func(w: Array) -> int: return w[-1].minutes)
	_check(long.max() >= 150 and p.week(11)[-1].minutes > long.max(), "the long ride grows to %d min, then comes the day" % long.max())
	# it begins where the rider is
	var b := _book()
	for i in 8: _ride(b, MON - 27 + i * 3, 40)
	p = _plan("fitness", 0, 6.0, [1, 3, 5])
	p.used_to(b, MON)
	_check(p.from < 100.0 and _sum(p.week(0, b, MON)) < 260 and _sum(p.week(6, b, MON)) > _sum(p.week(0, b, MON)) * 1.2, "somebody who rode %d min a week begins with %d and has %d in week 7" % [p.from, _sum(p.week(0, b, MON)), _sum(p.week(6, b, MON))])
	# success makes the next one longer, a struggle does not
	b = _book()
	p = _plan("fitness", 0, 5.0, [1, 3, 5])
	_ride(b, MON - 3, 25, "ramp")
	_ride(b, MON + 1, 45, "sweetspot", 1.0)
	_check(p._rung("sweetspot", b) == 1, "a good one leads to the next")
	_ride(b, MON + 8, 51, "sweetspot+1", 0.85)
	_check(p._rung("sweetspot", b) == 1, "a struggle repeats it")
	# missed
	b = _book()
	p = _plan("fitness", 0, 4.0, [1, 3, 4, 6])
	var week := p.week(1)
	var hard: Dictionary = _hard(week)[0]
	_ride(b, MON + 1, 60)
	_ride(b, MON + 3, 60)
	_ride(b, MON + 6, 60)
	print("      planned: ", _says(week), "   on the day after: ", _says(p.week(1, b, hard.day + 1)))
	var mended := p.week(1, b, hard.day + 1)
	var moved := mended.filter(func(o: Dictionary) -> bool: return o.has("moved"))
	_check(moved.size() <= 1 and mended.filter(func(o: Dictionary) -> bool: return o.has("given_up")).size() == 1, "a missed hard ride is moved or let go")
	p = _plan("fitness", 0, 4.0, [1, 2, 3, 4, 6])
	p.goal = "endurance"
	hard = _hard(p.week(1))[0]
	mended = p.week(1, b, hard.day + 1)
	moved = mended.filter(func(o: Dictionary) -> bool: return o.has("moved"))
	print("      planned: ", _says(p.week(1)), "   on the day after: ", _says(mended))
	_check(moved.size() == 1 and moved[0].moved == hard.day and Plan.is_hard(moved[0].workout), "here it is moved from %s to %s" % [Plan.day_name(hard.day), Plan.day_name(moved[0].day) if not moved.is_empty() else "-"])
	_ride(b, hard.day + 1, 50, "", 0.0, "Running")
	b.rides[-1].load = 70.0
	mended = p.week(1, b, hard.day + 2)
	moved = mended.filter(func(o: Dictionary) -> bool: return o.has("moved"))
	_check(moved.is_empty() or moved[0].day - hard.day - 1 >= 2, "not on the day after a hard run that the watch has recorded")
	# a watch workout counts as an easy day
	_check(Plan.state({day = hard.day + 1, workout = "ride+45", minutes = 45}, b, hard.day + 1) == "done", "a run instead of an easy ride counts")
	# weeks without anything
	b = _book()
	p = _plan("fitness", 0, 5.0, [1, 3, 5])
	for d: int in [1, 3, 5]: _ride(b, MON + d, 90)
	var full := _sum(p.week(4, b, MON + 6))
	var after := _sum(p.week(4, b, MON + 28))
	_check(after < full, "after three empty weeks the plan steps back: %d instead of %d min" % [after, full])
	var today := MON + 29
	_ride(b, MON + 29, 40)
	week = p.week(5, b, MON + 35)
	_check(week.any(func(o: Dictionary) -> bool: return o.workout == "ramp"), "and a test comes first: " + _says(week))
	# how one feels
	b = _book()
	for i in 6: _ride(b, MON - 20 + i * 3, 60, "ramp" if i == 3 else "")
	p = _plan("fitness", 8, 4.0, [1, 3, 5])
	today = _hard(p.week(1, b, MON))[0].day
	_check(Plan.is_hard(b.advice(today, 0, p)[0]), "a hard day: %s" % [b.advice(today, 0, p)])
	p.feel = ["tired", today]
	_check(b.advice(today, 0, p)[0] == "easy", "tired: %s" % [b.advice(today, 0, p)])
	p.feel = ["ill", today]
	_check(b.advice(today, 0, p)[0] == "", "ill: %s" % [b.advice(today, 0, p)])
	p.feel = ["fresh", today]
	_check(Plan.is_hard(b.advice(today, 1, p)[0]) and p.feeling(today + 1) == "", "fresh after a bad night: %s" % [b.advice(today, 1, p)])
	_check(p.over(MON + 100) and b.advice(MON + 100, 0, p)[0] == "" and p.at(MON + 100, b, MON + 100).is_empty(), "it ends: %s" % [b.advice(MON + 100, 0, p)])
	p.strength = true
	_check(p.week(1).filter(func(o: Dictionary) -> bool: return o.has("strength")).size() == 2, "strength training on the two hard days")
	var t := Time.get_ticks_msec()
	p.weeks = 20
	for i in 20: p.all(20, b, MON + 40)
	_check(Time.get_ticks_msec() - t < 400, "twenty plans in %d ms" % (Time.get_ticks_msec() - t))

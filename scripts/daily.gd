class_name Daily extends RefCounted
## One small task a day, the same all day for each rider. Kept in user://daily.cfg together with the days in a row.

const FILE := "user://daily.cfg"
## what is counted -> [text, how much, unit shown, needs the city map]
const TASKS := [
	["bridges", "Ride over two bridges of the Rhine", 2.0, "", true],
	["zone2", "Ten minutes in power zone 2", 600.0, "min", false],
	["marks", "Pass three landmarks", 3.0, "", true],
	["river", "Ten minutes along the Rhine", 600.0, "min", true],
	["fresh", "Two kilometres of streets that are new to you", 2000.0, "km", true],
	["sprint", "Win a sprint", 1.0, "", false],
	["stretch", "Ride a timed stretch from end to end", 1.0, "", true],
	["ride", "Thirty minutes in the saddle", 1800.0, "min", false],
	["met", "Meet two other riders", 2.0, "", false],
	["spin", "Five minutes at 90 rpm or more", 300.0, "min", false],
	["race", "Finish a race", 1.0, "", false],
	["marks", "Pass five landmarks", 5.0, "", true],
]

var who := ""
var task: Array = TASKS[0]
var done := 0.0
var finished := false
var streak := 0                     # days in a row, this one too once it is done
var total := 0
var _day := 0
var _file := ConfigFile.new()


func open(rider: String, day: int, city := true) -> void:
	who = rider
	_day = day
	_file = Keep.config(FILE)
	var list := TASKS.filter(func(t: Array) -> bool: return city or not t[4])
	task = list[posmod(hash("%s %d" % [rider, day / list.size()]) + day * 5, list.size())]      # 5 and 12, or 5 and 6, share no divisor: all of them come round
	var last: int = Keep.value(_file, who, "last", 0)
	finished = last == day
	streak = Keep.value(_file, who, "streak", 0) if day - last <= 1 else 0
	total = Keep.value(_file, who, "total", 0)
	done = Keep.value(_file, who, "done", 0.0) if Keep.value(_file, who, "day", 0) == day else 0.0


## True in the moment in which the task is done.
func add(what: String, amount: float) -> bool:
	if finished or what != task[0] or amount <= 0.0: return false
	done += amount
	if done < task[2] - 0.001: return false
	finished = true
	streak += 1
	total += 1
	save()
	return true


func save() -> void:
	if who == "": return
	_file.set_value(who, "day", _day)
	_file.set_value(who, "done", done)
	if finished:
		_file.set_value(who, "last", _day)
		_file.set_value(who, "streak", streak)
		_file.set_value(who, "total", total)
	Keep.store_config(_file, FILE)


func line() -> String:
	if finished: return Lang.t("Today's task is done") + (Lang.t("   ·   %d days in a row", streak) if streak > 1 else "")
	var so_far := ""
	if done > 0.0:
		var by: float = {"min": 60.0, "km": 1000.0}.get(task[3], 1.0)
		so_far = Lang.t("   ·   %s of %s%s", [Lang.num(floorf(done / by * 10.0) / 10.0, 1 if task[3] == "km" else 0), String.num(task[2] / by, 0), " " + task[3] if task[3] != "" else ""])
	return Lang.t("Today:  %s", task[1]) + so_far

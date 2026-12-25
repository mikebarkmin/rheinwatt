class_name Rivals extends RefCounted
## What the other cyclists remember of a rider: sprints, races, and how strong they have become. Kept in user://rivals.cfg.
## Their power is a share of the rider's FTP, so they grow with it; `form` comes on top.

const FILE := "user://rivals.cfg"
const FORM := [0.85, 1.25]
const UP := 1.03                      # after they have been beaten they train harder
const DOWN := 0.98

var who := ""
var _file := ConfigFile.new()


func open(rider: String) -> void:
	who = rider
	_file = Keep.config(FILE)


func of(name: String) -> Dictionary:
	return {form = 1.0, won = 0, lost = 0, margin = 0.0}.merged(_file.get_value(who, name, {}), true)


func form(name: String) -> float:
	return of(name).form


## margin: metres by which the rider was ahead.
func sprinted(name: String, margin: float) -> void:
	if absf(margin) < 0.05: return
	var m := of(name)
	m[ "won" if margin > 0.0 else "lost"] += 1
	m.margin = margin
	m.form = clampf(m.form * (UP if margin > 0.0 else DOWN), FORM[0], FORM[1])
	_keep(name, m)


func raced(place: int, field: int) -> void:
	var m := {count = 0, best = 99, wins = 0, form = 1.0}.merged(_file.get_value(who, "race", {}), true)
	m.count += 1
	m.best = mini(m.best, place)
	if place == 1: m.wins += 1
	m.form = clampf(m.form * (1.02 if place <= 3 else 0.98 if place > field - 3 else 1.0), FORM[0], 1.15)
	_keep("race", m)


func race() -> Dictionary:
	return {count = 0, best = 0, wins = 0, form = 1.0}.merged(_file.get_value(who, "race", {}), true)


func _keep(name: String, m: Dictionary) -> void:
	if who == "": return
	_file.set_value(who, name, m)
	Keep.store_config(_file, FILE)


## What somebody says who has sprinted against the rider before, or "".
func words(name: String) -> String:
	var m := of(name)
	if m.won + m.lost == 0: return ""
	var far := Lang.t("%.1f m", absf(m.margin)) if absf(m.margin) < 10.0 else "%.0f m" % absf(m.margin)
	if m.margin > 0.0:
		return [Lang.t("%s last time. I have trained since!", far), "You again! I want my rematch.", Lang.t("%d to %d for you. Not for long!", [m.won, m.lost]) if m.won > m.lost else "You are catching up. Again?"].pick_random()
	return [Lang.t("I had you by %s. Once more?", far), Lang.t("%d to %d for me. Rematch?", [m.lost, m.won]) if m.lost > m.won else "Now I am in form. Again?", "Back for more?"].pick_random()

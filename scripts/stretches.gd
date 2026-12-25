class_name Stretches extends RefCounted
## Timed stretches of the city: whoever rides from one end to the other, on whichever way beside it, is timed. Best times are
## kept for each rider and direction. Works in free roam and on GPX routes inside the city map.

const FILE := "user://stretches.cfg"
# name, one end, the other end, metres, gates that wide
const LIST := [
	["Oberkasseler Brücke", 51.23163, 6.77200, 51.23159, 6.76304, 624, 30],
	["Rheinkniebrücke", 51.22597, 6.75878, 51.21850, 6.76689, 1032, 75],
	["Theodor-Heuss-Brücke", 51.24266, 6.75173, 51.24848, 6.76187, 970, 40],
	["Flughafenbrücke", 51.27511, 6.71362, 51.27973, 6.70023, 1072, 45],
	["Luegallee", 51.23167, 6.76304, 51.23199, 6.74681, 1139, 25],
	["Hansaallee", 51.24524, 6.71618, 51.23170, 6.74696, 2676, 25],
	["Königsallee", 51.21739, 6.77879, 51.22712, 6.77858, 1177, 45],
	["Niederkasseler Deich", 51.24296, 6.75166, 51.25251, 6.72681, 2106, 25],
	["Rotterdamer Straße", 51.24853, 6.76232, 51.25927, 6.73234, 2458, 30],
	["Cecilienallee", 51.24853, 6.76232, 51.23657, 6.77191, 1554, 30],
	["Volmerswerther Deich", 51.18585, 6.74294, 51.18589, 6.76894, 1889, 25],
	["Lohauser Deich", 51.29686, 6.73161, 51.25805, 6.73282, 5562, 30],
	["Fahneburgstraße", 51.25143, 6.82405, 51.25466, 6.83659, 977, 25],
	["Rennbahnstraße", 51.25460, 6.83660, 51.24083, 6.84292, 1871, 25],
	["Hubbelrather Weg", 51.23926, 6.89034, 51.22635, 6.89719, 1572, 25],
	["Rotthäuser Weg", 51.23100, 6.87377, 51.25830, 6.87803, 3209, 25],
	["Reichswaldallee", 51.26713, 6.82744, 51.27547, 6.83526, 1097, 25],
	["Kalkumer Schloßallee", 51.29996, 6.80469, 51.30544, 6.74221, 4558, 25],
]

var who := ""                      # the rider whose times count
var running := {}                  # stretch * 2 + direction -> [distance at the start, seconds at the start]
var news := []                     # what the rider should hear about: [kind, name, seconds, best before or 0, metres]
var done := 0                      # this ride
var _ends := PackedVector2Array()
var _near := {}                    # end -> [least distance to it, distance ridden there, seconds there]
var _times := ConfigFile.new()


func _init() -> void:
	for l: Array in LIST:
		_ends.append(Streets.project(l[1], l[2]))
		_ends.append(Streets.project(l[3], l[4]))
	_times = Keep.config(FILE)


func reset(rider: String) -> void:
	who = rider
	_times = Keep.config(FILE)
	running.clear()
	news.clear()
	_near.clear()
	done = 0


func best(key: int) -> float:
	return Keep.value(_times, who, _name(key), 0.0)


func _name(key: int) -> String:
	return "%s %s" % [LIST[key >> 1][0], "back" if key & 1 else "there"]


## p: city metres. A gate is passed where the rider comes nearest to it.
func step(p: Vector2, distance: float, seconds: float) -> void:
	for e in _ends.size():
		var gate: float = LIST[e >> 1][6]
		var far := p.distance_to(_ends[e])
		if far < gate:
			if not _near.has(e) or far < _near[e][0] - 0.01:
				_near[e] = [far, distance, seconds, false]
			elif far > _near[e][0] + 3.0 and not _near[e][3]:
				_near[e][3] = true
				_passed(e, _near[e][1], _near[e][2])
		elif _near.has(e):
			if not _near[e][3]:
				_passed(e, _near[e][1], _near[e][2])
			_near.erase(e)
	for key: int in running.keys():
		if distance - running[key][0] > LIST[key >> 1][5] * 1.35 + 60.0:
			running.erase(key)


func _passed(e: int, distance: float, seconds: float) -> void:
	var i := e >> 1
	var arrived := i * 2 + (1 - (e & 1))          # it began at the other end
	if running.has(arrived):
		var gone: float = distance - running[arrived][0]
		if gone > LIST[i][5] * 0.8:
			var took: float = seconds - running[arrived][1]
			var before := best(arrived)
			if before == 0.0 or took < before:
				_times.set_value(who, _name(arrived), took)
				Keep.store_config(_times, FILE)
			news.append(["end", LIST[i][0], took, before, LIST[i][5]])
			done += 1
		running.erase(arrived)
	var key := i * 2 + (e & 1)
	running[key] = [distance, seconds]
	news.append(["start", LIST[i][0], 0.0, best(key), LIST[i][5]])


## Leaves out what the rider is not really on: it counts once a tenth is ridden towards the other end.
func current(p: Vector2, distance: float, seconds: float) -> Array:
	var found := []
	for key: int in running:
		var l: Array = LIST[key >> 1]
		var gone: float = distance - running[key][0]
		var left := p.distance_to(_ends[(key & ~1) + (1 - (key & 1))])
		if gone > 60.0 and gone + left < l[5] * 1.3 + 50.0 and (found.is_empty() or l[5] < found[4]):
			found = [l[0], seconds - running[key][1], best(key), clampf(gone / l[5], 0.0, 1.0), l[5]]
	return found

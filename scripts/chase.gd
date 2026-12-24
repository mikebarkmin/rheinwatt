class_name Chase extends RefCounted
## Makes a hard interval something to see: somebody rides ahead, and holding the target closes the gap. Whoever holds it to the end
## arrives there just before the interval is over; whoever does not sees them ride away.

const ENOUGH := 0.97                 # share of the work that is asked for

var gap := 0.0                       # metres
var from := 100.0
var watts := 0.0
var seconds := 0.0
var on := false
var caught := false
var _time := 0.0
var _work := 0.0


func start(metres: float, target: float, time: float) -> void:
	from = metres
	gap = metres
	watts = target
	seconds = time
	_time = 0.0
	_work = 0.0
	on = true
	caught = false


## True in the moment of catching.
func step(dt: float, power: float) -> bool:
	if not on: return false
	_time += dt
	_work += minf(power, watts * 1.15) * dt          # a short sprint is not the training that was meant
	var part := _work / (watts * seconds * ENOUGH)
	gap = maxf(from * (1.0 - part + maxf(_time / seconds - part, 0.0)), 0.0)
	if part >= 1.0:
		on = false
		caught = true
		return true
	return false

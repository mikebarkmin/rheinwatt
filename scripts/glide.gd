class_name Glide extends RefCounted
## The line the bicycle really takes: along the road, but changing sides gently and without corners.
## Works by distance, not by time, so a slow computer rides the same line.

const EASE := 7.0              # metres in which most of a move to the side is done
const LOOK := 4.0              # the direction is taken from this far behind and ahead

var offset := 0.0              # metres right of the middle
var _drift := 0.0              # sideways metres for each metre ridden
var _d := -1.0


## Where the bicycle is at distance d: {pos, dir, bend (radians for each metre, left is positive)}.
func step(route: Route, d: float) -> Dictionary:
	var gone := d - _d
	if _d < 0.0 or gone < 0.0 or gone > 40.0:
		offset = route.line_at(d)
		_drift = 0.0
	else:
		while gone > 0.0:            # a spring that never overshoots
			var s := minf(gone, 0.5)
			var want := route.line_at(d - gone + s)
			_drift += ((want - offset) / (EASE * EASE) * 4.0 - _drift * 4.0 / EASE) * s
			offset += _drift * s
			gone -= s
	_d = d
	var here := _point(route, d, offset)
	var back := minf(LOOK, d)
	var fore := minf(LOOK, route.length - d)
	# three chords one inside the other: turning starts and ends softly
	var dir := Vector3.ZERO
	for k: float in [1.0, 0.66, 0.33]:
		dir += _point(route, d + fore * k, offset + _drift * fore * k) - _point(route, d - back * k, offset - _drift * back * k)
	if dir.length_squared() < 0.0001:
		dir = route.at(minf(d + 1.0, route.length)) - route.at(maxf(d - 1.0, 0.0))
	var bend := 0.0
	if d > 8.0 and d < route.length - 8.0:
		var mid := route.at(d)
		var a := mid - route.at(d - 8.0)
		var b := route.at(d + 8.0) - mid
		bend = angle_difference(atan2(a.x, a.z), atan2(b.x, b.z)) / 8.0
	return {pos = here, dir = dir, bend = bend}


func _point(route: Route, d: float, lane: float) -> Vector3:
	return route.rider_at(d, lane) if route is Roam else route.at(d, lane)

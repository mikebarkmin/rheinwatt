class_name Glide extends RefCounted
## The line the bicycle really takes: along the road, but changing sides gently and without corners.
## Works by distance, not by time, so a slow computer rides the same line.

const EASE := 7.0              # metres in which most of a move to the side is done
const LOOK := 4.0              # the direction is taken from this far behind and ahead
const PARTS := 8
const TURN := 12.0             # so near to where the rider turns round, the way across the road counts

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
	var dir := _heading(route, d)
	var bend := 0.0
	if d > 8.0 and d < route.length - 8.0:
		var mid := route.at(d)
		var a := mid - route.at(d - 8.0)
		var b := route.at(d + 8.0) - mid
		bend = angle_difference(atan2(a.x, a.z), atan2(b.x, b.z)) / 8.0
	return {pos = here, dir = dir, bend = bend}


## The direction of the road averaged over LOOK metres behind and ahead, most of it from near by: turning starts and ends softly,
## and in a hairpin the bicycle comes round evenly, where a line from behind to ahead would shrink to nothing and flip over.
func _heading(route: Route, d: float) -> Vector3:
	var back := minf(LOOK, d)
	var fore := minf(LOOK, route.length - d)
	var dir := Vector3.ZERO
	if route is Roam:
		var span: Vector2 = route.road_span(d)
		if minf(d - span.x, span.y - d) < TURN and (span.x > 0.0 or span.y < route.length):      # changing sides to head back
			for k: float in [1.0, 0.66, 0.33]:
				dir += _point(route, d + fore * k, offset + _drift * fore * k) - _point(route, d - back * k, offset - _drift * back * k)
			if dir.length_squared() > 0.0001:
				return dir
	var last := NAN
	var yaw := 0.0
	var sum := 0.0
	var weight := 0.0
	var a := route.at(d - back)
	var low := a.y
	var high := a.y
	for k in PARTS:
		var share := (k + 0.5) / PARTS
		var b := route.at(d - back + (back + fore) * (k + 1) / PARTS)
		var step := Vector2(b.x - a.x, b.z - a.z)
		if step.length_squared() > 0.0001:
			yaw = step.angle() if is_nan(last) else yaw + angle_difference(last, step.angle())
			last = step.angle()
			var w := 1.3 - absf(share * 2.0 - 1.0)
			sum += yaw * w
			weight += w
		a = b
		high = b.y
	if weight == 0.0:
		return Vector3.FORWARD
	var way := Vector2.from_angle(sum / weight + atan(_drift))
	return Vector3(way.x, (high - low) / maxf(back + fore, 1.0), way.y)


func _point(route: Route, d: float, lane: float) -> Vector3:
	return route.rider_at(d, lane) if route is Roam else route.at(d, lane)

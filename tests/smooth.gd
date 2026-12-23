extends SceneTree
## The bicycle takes bends evenly: godot --headless --path . -s tests/smooth.gd

var bad := 0


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	bad += int(not good)


## Largest change of the turning rate, degrees per metre within two metres; and the largest step to the side in half a metre.
func ride(r: Route, top: float) -> Array:
	var glide := Glide.new()
	var rates := []
	var before := NAN
	var worst := 0.0
	var step := 0.0
	var last := Vector3.INF
	var d := 20.0
	while d < minf(r.length - 20.0, top):
		var way := glide.step(r, d)
		var yaw := atan2(way.dir.x, way.dir.z)
		if not is_nan(before):
			rates.append(rad_to_deg(angle_difference(before, yaw)) * 2.0)
			step = maxf(step, last.distance_to(way.pos))
		before = yaw
		last = way.pos
		d += 0.5
	for i in range(4, rates.size()):
		worst = maxf(worst, absf(rates[i] - rates[i - 4]) / 2.0)
	return [worst, step]


func _init() -> void:
	var loop := Route.new()
	loop.load_gpx("res://routes/oberkassel.gpx")
	var got := ride(loop, 5000.0)
	ok("recorded ride without jerks (%.1f degrees)" % got[0], got[0] < 6.0)
	ok("and without jumps (%.2f m)" % got[1], got[1] < 1.2)
	var net := Streets.shared()
	if net:
		for street in ["Luegallee", "Kaiser-Friedrich-Ring", "Hansaallee", "Niederkasseler Straße"]:
			var r := Roam.new(net, net.find(street), "")
			r.plan(400.0)
			got = ride(r, 900.0)
			ok("%s without jerks (%.1f degrees)" % [street, got[0]], got[0] < 6.0 and got[1] < 1.2)
		# choosing another street must not move the road under the rider
		var r := Roam.new(net, net.find("Luegallee"), "")
		var moved := 0.0
		var d := 0.0
		var changes := 0
		while d < 1500.0:
			r.plan(d)
			var here := r.at(d, 1.0)
			var on := r.at(d + 4.0, 1.0)
			var j := r.next_junction(d)
			if not j.is_empty() and j.arc < d + Roam.LOCK + 2.0:
				r.steer(d, 1 if j.pick == 0 else -1)
				changes += 1
				moved = maxf(moved, maxf(here.distance_to(r.at(d, 1.0)), on.distance_to(r.at(d + 4.0, 1.0))))
			d += 1.0
		ok("the road stays still under the rider (%.2f m in %d changes)" % [moved, changes], changes > 3 and moved < 0.05)
	quit(mini(bad, 1))

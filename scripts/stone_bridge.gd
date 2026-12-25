class_name StoneBridge
## The old bridges of stone: walls with round arches below the deck, in place of the slab of ChunkBuilder._decks.

const GRASS := Color("7fb552")
## Where (lat, lon), how many arches, metres of a pier along the bridge, from the deck to the crown of an arch, and the rise of the arch.
## shift: metres the piers are moved along the bridge, so that none stands in a way below.
## The numbers of arches and the sizes are estimated from photographs and the length in the map.
const ALL := [
	{at = Vector2(51.332860, 6.944609), arches = 5, shift = 6.2, pier = 3.6, crown = 1.9, rise = 9.0, wall = Color("b58a6c"), ring = Color("93694f"), rail = Color("a5483f")},
	{at = Vector2(51.317750, 6.917382), arches = 1, pier = 1.2, crown = 0.55, rise = 1.5, wall = Color("a08d7c"), ring = Color("7f6c60"), grass = true},
]

## Bridges over the canal of the Königsallee: their walls and balustrades come with the sight, see LandmarksCenter._koe.
const RAILED := [Vector2(51.224378, 6.778864), Vector2(51.223035, 6.778819), Vector2(51.221517, 6.778768)]


static func railed(net: Streets, s: int) -> bool:
	return RAILED.any(func(m: Vector2) -> bool: return net.flat(net.sa[s]).distance_to(Landmarks.to_city(m.x, m.y)) < 25.0)


## The entry of a bridge way, with its length in metres; {} for all others.
static func of(net: Streets, s: int) -> Dictionary:
	var way := net.sway[s]
	for e: Dictionary in ALL:
		var at := Landmarks.to_city(e.at.x, e.at.y)
		if net.flat(net.sa[s]).distance_to(at) > 90.0:
			continue
		var from := s
		while from > 0 and net.sway[from - 1] == way:
			from -= 1
		var long := 0.0
		var hit := false
		while from < net.sway.size() and net.sway[from] == way:
			var a := net.flat(net.sa[from])
			var b := net.flat(net.sb[from])
			long += a.distance_to(b)
			hit = hit or Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < 2.0
			from += 1
		if hit:
			return e.merged({long = long})
	return {}


## Metres from the deck down to the arch, d metres from the start of the bridge; -1 in a pier.
static func soffit(e: Dictionary, d: float) -> float:
	var span: float = e.long / e.arches
	var x: float = absf(fposmod(d, span) - span / 2.0) / (span / 2.0 - e.pier / 2.0)
	return -1.0 if x > 1.0 else e.crown + e.rise * (1.0 - sqrt(1.0 - x * x))


## One piece of the bridge from p to q, d0 to d1 metres from its start. rp, rq: one metre to the right at both ends,
## ground: height of the land at x, z. quad: see ChunkBuilder._decks.
static func piece(quad: Callable, e: Dictionary, p: Vector3, q: Vector3, rp: Vector3, rq: Vector3, half: float, d0: float, d1: float, ground: Callable) -> void:
	var span: float = e.long / e.arches
	d0 -= float(e.get("shift", 0.0))
	d1 -= float(e.get("shift", 0.0))
	var cuts := [d0, d1]
	for i in range(1, ceili((d1 - d0) / 0.8)):
		cuts.append(d0 + i * 0.8)
	for i in range(floori(d0 / span), ceili(d1 / span) + 1):
		for x: float in [i * span - e.pier / 2.0, i * span + e.pier / 2.0]:
			if x > d0 and x < d1:
				cuts.append(x)
	cuts.sort()
	var along := (q - p).normalized()
	for i in range(1, cuts.size()):
		var u: float = cuts[i - 1]
		var w: float = cuts[i]
		if w - u < 0.001:
			continue
		var f := (u - d0) / (d1 - d0)
		var g := (w - d0) / (d1 - d0)
		var a := p.lerp(q, f)
		var b := p.lerp(q, g)
		var ra := rp.lerp(rq, f) * half
		var rb := rp.lerp(rq, g) * half
		var pier := soffit(e, (u + w) / 2.0) < 0.0
		var low_a: float = ground.call(a.x, a.z) - 1.0
		var low_b: float = ground.call(b.x, b.z) - 1.0
		var ya := low_a if pier else a.y - soffit(e, clampf(u, u + 0.0005, w))
		var yb := low_b if pier else b.y - soffit(e, clampf(w, u, w - 0.0005))
		for side: float in [-1.0, 1.0]:
			var out := (ra * side).normalized()
			var a1 := a + ra * side
			var b1 := b + rb * side
			quad.call([a1, b1, Vector3(b1.x, yb, b1.z), Vector3(a1.x, ya, a1.z)], out, e.wall)
			if not pier:                   # the ring of stones round the arch
				var far := out * 0.04
				var tall := minf(0.7, e.crown * 0.6)
				quad.call([Vector3(a1.x, ya + tall, a1.z) + far, Vector3(b1.x, yb + tall, b1.z) + far, Vector3(b1.x, yb, b1.z) + far, Vector3(a1.x, ya, a1.z) + far], out, e.ring)
		if pier:
			for end: Array in [[u, a, ra, low_a, -along], [w, b, rb, low_b, along]]:
				if absf(absf(fposmod(end[0] + span / 2.0, span) - span / 2.0) - e.pier / 2.0) < 0.002:
					var c: Vector3 = end[1]
					var r: Vector3 = end[2]
					var top: float = c.y - e.crown - e.rise
					quad.call([Vector3(c.x + r.x, top, c.z + r.z), Vector3(c.x - r.x, top, c.z - r.z), Vector3(c.x - r.x, end[3], c.z - r.z), Vector3(c.x + r.x, end[3], c.z + r.z)], end[4], e.ring)
		else:
			quad.call([Vector3(a.x + ra.x, ya, a.z + ra.z), Vector3(b.x + rb.x, yb, b.z + rb.z), Vector3(b.x - rb.x, yb, b.z - rb.z), Vector3(a.x - ra.x, ya, a.z - ra.z)], Vector3.DOWN, e.ring)

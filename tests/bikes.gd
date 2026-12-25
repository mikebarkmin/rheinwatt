extends SceneTree
## Checks every rider on every bike and the choice between them:  godot --headless --path . -s tests/bikes.gd
var failed := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failed += 1


func _init() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "":      # it may save settings, so it must never see the real ones
		print("Not started: this test needs an XDG_DATA_HOME of its own. Use tests/all.sh.")
		quit(1)
		return
	_run.call_deferred()


## Distance from a point to the nearest vertex drawn with one of these looks.
func nearest(mesh: Mesh, looks: Array, p: Vector3) -> float:
	var best := INF
	for s in mesh.get_surface_count():
		if mesh.surface_get_name(s) in looks:
			for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]: best = minf(best, v.distance_to(p))
	return best


## How far it is from a point to the nearest triangle that way, or a little against it.
func under(corners: PackedVector3Array, p: Vector3, way: Vector3) -> float:
	var best := INF
	for i in range(0, corners.size(), 3):
		if absf(corners[i].y - p.y) > 0.4: continue
		var hit: Variant = Geometry3D.ray_intersects_triangle(p - way * 0.02, way, corners[i], corners[i + 1], corners[i + 2])
		if hit != null: best = minf(best, p.distance_to(hit))
	return best


func looks_ok(file: String, want: Array, known: Dictionary) -> bool:
	var mesh: Mesh = load(file)
	var have := {}
	for s in mesh.get_surface_count(): have[mesh.surface_get_name(s)] = true
	for look: String in want:
		if not have.erase(look) or not known.has(look): return false
	return have.is_empty()


## A rider's mesh as it is drawn: look -> [points, normals, triangles, points in the sculpted pose]. moves: one per bone.
func bent(file: String, moves: Array, place := Transform3D.IDENTITY) -> Dictionary:
	var mesh: Mesh = load(file)
	var out := {}
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		for k in a[Mesh.ARRAY_VERTEX].size():
			var v: Vector3 = a[Mesh.ARRAY_VERTEX][k]
			var n: Vector3 = a[Mesh.ARRAY_NORMAL][k]
			if moves:
				var w := Vector3.ZERO
				var m := Vector3.ZERO
				for j in 4:
					var move: Transform3D = moves[a[Mesh.ARRAY_BONES][k * 4 + j]]
					w += move * v * a[Mesh.ARRAY_WEIGHTS][k * 4 + j]
					m += move.basis * n * a[Mesh.ARRAY_WEIGHTS][k * 4 + j]
				points.append(w)
				normals.append(m.normalized())
			else:
				points.append(place * v)
				normals.append((place.basis * n).normalized())
		out[mesh.surface_get_name(s)] = [points, normals, a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_VERTEX]]
	return out


func solid(surfaces: Array) -> TriangleMesh:
	var faces := PackedVector3Array()
	for s: Array in surfaces:
		for i: int in s[2]: faces.append(s[0][i])
	var t := TriangleMesh.new()
	t.create_from_faces(faces)
	return t


## Share of these skin points that have cloth over them, close by. Leave out the cut ends hidden inside the clothes.
func covered(skin: Array, pick: Callable, cloth: TriangleMesh, near := 0.03) -> float:
	var n := 0
	var ok := 0
	for k in skin[0].size():
		if not pick.call(skin[3][k]): continue
		n += 1
		var hit := cloth.intersect_ray(skin[0][k], skin[1][k])
		if hit and hit.position.distance_to(skin[0][k]) < near: ok += 1
	return float(ok) / n if n else 0.0


func _rider(who: String) -> void:
	var files := RiderKit.files()
	for name: String in files:
		if files[name][0] != who: continue
		var want := {}
		for look: String in files[name][1].values(): want[look] = true
		check(looks_ok("res://models/%s.res" % name, want.keys(), RiderKit.LOOKS) and ResourceLoader.exists("res://models/light/%s.res" % name), "%s has all its looks, and a light copy" % name)


## No skin and no hair shows through any of the clothes, through a turn of the cranks.
func _clothes(who: String) -> void:
	var rest := RiderKit.rest(who)
	var r := Cyclist.new("cross", who)
	root.add_child(r)
	var worst := {}
	for step in 4:
		r.pose(step * TAU / 4 + 0.4, 0.0)
		var moves := []
		for i in rest.size(): moves.append(r.skeleton.get_bone_pose(i) * rest[i].affine_inverse())
		# what is left of the skin or sock below each garment has to end under its cloth: [bibs, look, on the shin, from, to in metres along the bone]
		for m: Array in [["knee", "skin", true, 0.058, 0.078], ["tights", "white", true, 0.386, 0.393], ["loose", "skin", false, 0.285, 0.335]]:
			var b := bent("res://models/%s_bibs_%s.res" % [who, m[0]], moves)
			var pick := func(v: Vector3) -> bool:
				var bone: Transform3D = rest[(1 if v.x < 0 else 5) + int(m[2])]
				var t := (v - bone.origin).dot(bone.basis.y)
				return t > m[3] and t < m[4]
			worst[m[0]] = minf(worst.get(m[0], 1.0), covered(b[m[1]], pick, solid([b.shorts]), 0.05 if m[0] == "loose" else 0.03))
		if step: continue
		var sleeve := bent("res://models/%s_arms_long.res" % who, moves)
		worst.long = covered(sleeve.skin, func(v: Vector3) -> bool:
				var bone: Transform3D = rest[4 if v.x < 0 else 8]
				var t := (v - bone.origin).dot(bone.basis.y)
				return t > 0.227 and t < 0.239, solid([sleeve.sleeve, sleeve.white]))
	for m: String in worst: check(worst[m] > 0.99, "%s: skin and socks end under the cloth: %s (%.1f %% covered)" % [who, m, worst[m] * 100])
	r.free()
	# all hair stays under every helmet: seen from the middle of the head, the shell lies outside
	var hair := PackedVector3Array()
	for m: String in RiderKit.WEAR.hair:
		var style: Dictionary = RiderKit.WEAR.hair[m]
		for part: String in ["hair", "tail"] if style.has("tail") else ["hair"]:
			var parts := bent("res://models/%s_%s_%s.res" % [who, part, m], [], Transform3D(Basis.IDENTITY, style.at if part == "tail" else Vector3.ZERO))
			for look: String in parts: hair.append_array(parts[look][0])
	var middle := Vector3(0, 0.03, 0)
	for m: String in RiderKit.WEAR.helmet:
		var shell := bent("res://models/helmet_%s.res" % m, [])
		var all := []
		for look: String in shell: all.append(shell[look])
		var hat := solid(all)
		var n := 0
		var out := 0.0
		for v: Vector3 in hair:
			if v.y < 0.078: continue
			n += 1
			var dir := (v - middle).normalized()
			if hat.intersect_ray(v, dir).is_empty():
				var hit := hat.intersect_ray(middle + dir * 0.4, -dir)
				if hit: out = maxf(out, v.distance_to(hit.position))
		check(n > 200 and out < 0.004, "%s: every hairstyle stays under the helmet %s (%.1f mm out)" % [who, m, out * 1000])


## Glasses stand clear of eyes, lashes and brows, and hanging hair stays out of the clothes while it sways.
func _face(who: String) -> void:
	var head := bent("res://models/%s_head.res" % who, [])
	for m: String in RiderKit.WEAR.glasses.keys().slice(1):
		var lens: Array = bent("res://models/%s_glasses_%s.res" % [who, m], []).lens
		var glass := solid([lens])
		var gap := INF
		var seen := 0
		for look: String in ["eye_white", "lash", "brow", "skin"]:
			for v: Vector3 in head[look][0]:
				if v.z > -0.06: continue
				var hit := glass.intersect_ray(Vector3(v.x, v.y, -0.3), Vector3.BACK)
				if hit.is_empty(): continue
				gap = minf(gap, v.z - hit.position.z)
				seen += 1
		check(seen > 100 and gap > 0.002, "%s: %s glasses touch neither eyes nor brows (%.1f mm)" % [who, m, gap * 1000])
	var r := Cyclist.new("cross", who)
	root.add_child(r)
	for m: String in RiderKit.WEAR.hair:
		if not RiderKit.WEAR.hair[m].has("tail"): continue
		var worst := 0.0
		for jersey: String in RiderKit.WEAR.jersey:
			r.free()
			r = Cyclist.new("cross", who, {"hair": {"model": m}, "jersey": {"model": jersey}})
			root.add_child(r)
			var rest := RiderKit.rest(who)
			var moves := range(rest.size()).map(func(i: int) -> Transform3D: return r.skeleton.get_bone_pose(i) * rest[i].affine_inverse())
			var cloth := solid(bent("res://models/%s_jersey_%s.res" % [who, jersey], moves).values())
			for step in 4:
				r.pose(step * TAU / 4 + 0.6, 0.0)
				for t in r.tails:
					var hangs := bent("res://models/%s_tail_%s.res" % [who, m], [], r.head.transform * t.transform * t.get_child(0).transform)
					for look: String in hangs:
						for v: Vector3 in hangs[look][0]:
							var above := cloth.intersect_ray(v, Vector3.UP)      # inside there is cloth above and below
							var below := cloth.intersect_ray(v, Vector3.DOWN)
							if above and below: worst = maxf(worst, minf(above.position.distance_to(v), below.position.distance_to(v)))
		check(worst < 0.004, "%s: %s hangs clear of every jersey (%.1f mm in)" % [who, m, worst * 1000])
	r.free()


## Hair and eye colours: the riders' own are exact, all others keep the same order of light and dark.
func _colours() -> void:
	var ok := true
	for who: String in RiderKit.RIDERS:
		var plain := RiderKit.outfit()
		for kind: String in ["hair", "brow", "iris", "iris_mid", "iris_light", "iris_glow"]: ok = ok and RiderKit.natural(who, kind, plain) == RiderKit.RIDERS[who][kind]
	check(ok, "without a choice hair, brows and eyes have the riders' own colours")
	ok = RiderKit.HAIR_PALETTE.has(RiderKit.standard("hair", 0, "woman")) and RiderKit.HAIR_PALETTE.has(RiderKit.standard("hair", 0, "man")) and RiderKit.EYE_PALETTE.has(RiderKit.standard("eyes", 0, "woman")) and RiderKit.EYE_PALETTE.has(RiderKit.standard("eyes", 0, "man"))
	check(ok, "the riders' own colours are among the choices")
	for c: String in RiderKit.HAIR_PALETTE:
		var wear := RiderKit.outfit({"hair": {"colors": [c]}})
		ok = ok and RiderKit.natural("man", "brow", wear).get_luminance() < Color(c).get_luminance()
	check(ok, "brows are darker than the hair")
	for c: String in RiderKit.EYE_PALETTE:
		var wear := RiderKit.outfit({"eyes": {"colors": [c]}})
		var light: Array = ["iris", "iris_mid", "iris_light", "iris_glow"].map(func(k: String) -> float: return RiderKit.natural("man", k, wear).get_luminance())
		for i in 3: ok = ok and light[i + 1] > light[i] + 0.02
	check(ok, "every eye colour has its four shades from dark to bright")


## The rider fits the bike and the clothes fit the rider, through a turn of the cranks.
func _fit(who: String, id: String) -> void:
	var name := "%s on the %s bike" % [who, id]
	var r := Cyclist.new(id, who)
	root.add_child(r)
	var rest := RiderKit.rest(who)
	var saddle := -INF
	var seat: Mesh = load("res://models/%s_body.res" % id)
	for i in seat.get_surface_count():
		for v: Vector3 in seat.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if absf(v.x) < 0.06 and v.z > 0.2 and v.z < 0.26: saddle = maxf(saddle, v.y)
	var gap := 0.0
	var wrist := 0.0
	var ankle := 0.0
	var joint := 0.0
	var cuff := 1.0
	var hem := 1.0
	var sock := 1.0
	var sit := Vector2(INF, -INF)
	var watch := Vector2(INF, -INF)
	for s in [-1, 1]: gap = maxf(gap, nearest(seat, ["hood"], r.grips[s]))
	for step in 8:
		r.pose(step * TAU / 8, 0.0)
		var pose := []
		var moves := []
		for i in rest.size():
			pose.append(r.skeleton.get_bone_pose(i))
			moves.append(pose[i] * rest[i].affine_inverse())
		for i in 2:
			var s: int = [-1, 1][i]
			var foot: Vector3 = pose[2 + i * 4] * Vector3(0, RiderKit.SHIN, 0)
			ankle = maxf(ankle, absf(Vector2(foot.y, foot.z).distance_to(Vector2(r.shoes[i].position.y, r.shoes[i].position.z)) - Vector2(0.078, 0.046).length()))
			wrist = maxf(wrist, (pose[4 + i * 4] * Vector3(0, RiderKit.FORE, 0)).distance_to(r.grips[s] + Cyclist.P(RiderKit.WRIST.x, RiderKit.WRIST.y, s * RiderKit.WRIST.z)))
			joint = maxf(joint, (pose[1 + i * 4] * Vector3(0, RiderKit.THIGH, 0)).distance_to(pose[2 + i * 4].origin))
			joint = maxf(joint, (pose[3 + i * 4] * Vector3(0, RiderKit.UPPER, 0)).distance_to(pose[4 + i * 4].origin))
		if step % 2: continue
		var limbs := bent("res://models/%s_bibs_shorts.res" % who, moves)
		var arms := bent("res://models/%s_arms_bare.res" % who, moves)
		var bottom := INF
		for v: Vector3 in limbs.shorts[0]:
			if absf(v.x) < 0.05 and v.z > 0.2 and v.z < 0.26: bottom = minf(bottom, v.y)
		sit = Vector2(minf(sit.x, saddle - bottom), maxf(sit.y, saddle - bottom))
		# along a bone: how far down it a point of the sculpted pose lies
		var shorts := solid([limbs.shorts, limbs.red])
		var socks := solid([limbs.white])
		hem = minf(hem, covered(limbs.skin, func(v: Vector3) -> bool:
				var b := rest[1 if v.x < 0 else 5]
				var t := (v - b.origin).dot(b.basis.y)
				return v.y < 0.95 and v.z > -0.15 and t > 0.27 and t < 0.296, shorts))
		sock = minf(sock, covered(limbs.skin, func(v: Vector3) -> bool: return v.y < 0.55 and (v - rest[2 if v.x < 0 else 6].origin).dot(rest[2 if v.x < 0 else 6].basis.y) > 0.265 and (v - rest[2 if v.x < 0 else 6].origin).dot(rest[2 if v.x < 0 else 6].basis.y) < 0.2815, socks))
		if step: continue      # the arms don't move with the cranks
		for s in [-1, 1]:
			var hand := bent("res://models/gloves_short.res", [], Transform3D(Basis.from_scale(Vector3(-s, 1, 1)), r.grips[s]))
			var fore := rest[4 if s < 0 else 8]
			cuff = minf(cuff, covered(arms.skin, func(v: Vector3) -> bool: return v.x * s > 0.15 and v.y > 0.9 and v.y < 1.1 and (v - fore.origin).dot(fore.basis.y) > 0.249 and (v - fore.origin).dot(fore.basis.y) < 0.2585, solid([hand.red, hand.black])))
		var strap := solid([arms.black])
		var axis := rest[4]
		for k in 24:      # from the middle of the wrist outwards: skin first, then the strap
			var from: Vector3 = axis * Vector3(0, 0.206, 0)
			var dir := axis.basis * Vector3(cos(k * TAU / 24), 0, sin(k * TAU / 24))
			var m: Transform3D = moves[4]
			var a := solid([arms.skin]).intersect_ray(m * from, m.basis * dir)
			var b := strap.intersect_ray(m * from + m.basis * dir * 0.2, -(m.basis * dir))
			if a and b:
				var d: float = b.position.distance_to(m * from) - a.position.distance_to(m * from)
				watch = Vector2(minf(watch.x, d), maxf(watch.y, d))
			else: watch.x = -1.0
	check(gap < 0.045, "%s: both hands are on the hoods (%.0f mm)" % [name, gap * 1000])
	check(wrist < 0.002, "%s: arms end at the gloves (%.1f mm)" % [name, wrist * 1000])
	check(ankle < 0.004, "%s: legs end in the shoes (%.1f mm)" % [name, ankle * 1000])
	check(joint < 0.002, "%s: knees and elbows stay joined (%.1f mm)" % [name, joint * 1000])
	check(cuff > 0.99, "%s: no skin shows through the glove cuffs (%.0f %% covered)" % [name, cuff * 100])
	check(hem > 0.99, "%s: no skin shows through the shorts (%.0f %% covered)" % [name, hem * 100])
	check(sock > 0.99, "%s: no skin shows through the socks (%.0f %% covered)" % [name, sock * 100])
	check(watch.x > 0.0005 and watch.y < 0.012, "%s: the watch lies on the wrist all round (%.1f to %.1f mm thick)" % [name, watch.x * 1000, watch.y * 1000])
	var moved := 0.0      # the hem stays put when the arms reach for another bike
	var trunk := bent("res://models/%s_jersey_short.res" % who, range(rest.size()).map(func(i: int) -> Transform3D: return r.skeleton.get_bone_pose(i) * rest[i].affine_inverse()))
	for look: String in ["white", "blue"]:
		for k in trunk[look][0].size():
			if trunk[look][3][k].y < 1.1 and trunk[look][3][k].z > 0.05: moved = maxf(moved, trunk[look][0][k].distance_to(trunk[look][3][k]))
	check(moved < 0.001, "%s: the jersey's hem stays at the hips (%.1f mm)" % [name, moved * 1000])
	check(sit.x > 0.0 and sit.y < 0.045, "%s: sits on the saddle all the way round (%.0f to %.0f mm into the padding)" % [name, sit.x * 1000, sit.y * 1000])
	r.free()


func _bike(id: String) -> void:
	var r := Cyclist.new(id)
	root.add_child(r)
	var kit: Dictionary = r.kit
	for g: String in kit.groups:
		var want := {}
		for look: String in kit.groups[g].values(): want[look] = true
		if g == "body": for w: Array in kit.words: want[w[1]] = true
		check(looks_ok("res://models/%s_%s.res" % [id, g], want.keys(), BikeKit.LOOKS), "%s: %s has all its looks" % [id, g])
	for w: Array in kit.words: check(not w[1] in kit.groups.body.values(), "%s: the word %s has a look of its own, or it would replace parts" % [id, w[0]])
	for of: String in ["", "light/"]:
		var box: AABB = load("res://models/%s%s_body.res" % [of, id]).get_aabb()
		check(box.position.y > 0.0 and box.end.y < 1.02 and box.position.z > -1.0 and box.end.z < 0.8 and box.size.x < 0.5, "%s%s: no part hangs in the air (%.2f to %.2f m)" % [of, id, box.position.y, box.end.y])
	for model: String in RiderKit.WEAR.neon:
		var n := Cyclist.new(id, "woman", {"neon": {"model": model, "colors": ["ff5cf0", "3effa0"]}})
		var on := Neon.lit(id, n.outfit)
		var in_wheels := n.wheels.all(func(w: Node3D) -> bool: return w.get_children().any(func(c: Node) -> bool: return c.name.begins_with("neon")))
		var on_frame := n.get_children().any(func(c: Node) -> bool: return c.name.begins_with("neon"))
		check(on_frame == on[0] and in_wheels == on[1] and on == {"own": [id == "future", id == "future"], "frame": [true, false], "wheels": [false, true], "both": [true, true], "none": [false, false]}[model], "%s: neon %s shines where it should" % [id, model])
		n.free()
	var corners := (load("res://models/%s_body.res" % id) as Mesh).get_faces()
	for line: Array in kit.neon:
		var gap := 0.0
		for p: Vector3 in line: gap = maxf(gap, minf(under(corners, p, Vector3.LEFT), under(corners, p, Vector3.FORWARD)))
		check(gap < 0.008, "%s: the light tubes lie on the frame (%.1f mm away at most)" % [id, gap * 1000])
	var wheel: AABB = load("res://models/%s_wheel.res" % id).get_aabb()
	check(absf(wheel.size.y / 2 - kit.wheel) < 0.004 and absf(kit.rear.y - kit.wheel) < 0.008, "%s: wheels stand on the road" % id)
	var body: Mesh = load("res://models/%s_body.res" % id)
	var d := nearest(body, ["screen"], Cyclist.P(kit.computer.x, kit.computer.y))
	check(d < 0.05, "%s: numbers sit on the bike computer (%.0f mm)" % [id, d * 1000])
	var worst := 0.0
	var reach := 0.0
	for i in 24:
		r.pose(i * TAU / 24, 0.0)
		for p in 2:
			var c: Vector3 = r.pedals[p].position
			worst = maxf(worst, absf(Vector2(-c.z, c.y).distance_to(Cyclist.BB) - Cyclist.CRANK))
			reach = maxf(reach, r.shoes[p].position.distance_to(c))
	check(worst < 0.001 and reach < 0.09, "%s: feet and pedals stay on the cranks" % id)
	r.free()


## The menu for the outfit: every model can be put on, colours arrive, and the rider rides on in them.
func _wardrobe(main: Node) -> void:
	var w: Control = main.ui.wardrobe
	main.ui.outfit_button.pressed.emit()
	check(w.visible and not main.ui.menu.visible, "the outfit menu opens")
	var ok := true
	for slot: String in RiderKit.WEAR:
		w.show_slot(slot)
		for m: String in w.models:
			w.models[m].pressed.emit()
			await process_frame
			var part := "straps" if slot == "helmet" else ""
			var worn: String = RiderKit.hair_style("man", main.rider.outfit) if slot == "hair" else main.rider.outfit[slot].model
			ok = ok and worn == m and main.rider.who == "man" and main.rider.bike == "cross"
			if part: ok = ok and main.rider.head.has_node("man_straps") == RiderKit.WEAR.helmet[m].straps
		ok = ok and w.models.size() == (RiderKit.WEAR[slot].size() if RiderKit.WEAR[slot].size() > 1 else 0) and w.swatches.size() == RiderKit.COLOURS[slot].size()
	check(ok, "every model of every slot can be put on")
	w.show_slot("hair")
	w.models.short.pressed.emit()
	check(main.rider.outfit.hair.model == "" and main.rider.head.has_node("man_hair_short"), "the rider's own hair is no choice of its own")
	w.models.braids.pressed.emit()
	w.swatches[0]["ffa8c8"].pressed.emit()
	w.show_slot("eyes")
	w.swatches[0]["3a9a3c"].pressed.emit()
	w.show_slot("glasses")
	w.models.round.pressed.emit()
	await process_frame
	check(main.rider.tails.size() == 2 and main.rider.head.has_node("man_glasses_round"), "braids and glasses are put on")
	w.show_slot("jersey")
	for b: Button in w.done.get_parent().get_children().slice(0, 2):      # Team kit, Surprise me
		b.pressed.emit()
		var now: Dictionary = main.rider.outfit
		check(now.hair == {"model": "braids", "colors": ["ffa8c8"]} and now.eyes.colors == ["3a9a3c"], "%s leaves hair and eyes alone" % b.text)
		if b.text == "Team kit": check(now.glasses == RiderKit.outfit().glasses and now.helmet == RiderKit.outfit().helmet, "the team kit has no glasses")
	w.show_slot("jersey")
	w.models.short.pressed.emit()
	w.patterns.hoops.pressed.emit()
	w.show_slot("shoes")
	w.models.lace.pressed.emit()
	w.swatches[0]["ffd23e"].pressed.emit()
	await process_frame
	var shoe: MeshInstance3D = main.rider.shoes[0].get_child(0)
	var yellow := false
	for s in shoe.mesh.get_surface_count():
		if shoe.mesh.surface_get_name(s) == "shoe": yellow = shoe.get_surface_override_material(s).get_shader_parameter("col") == Color("ffd23e")
	check(yellow, "the rider wears the chosen colour at once")
	for i in 20: main.ui.wardrobe.wear(w.surprise())
	check(main.rider.outfit == RiderKit.outfit(main.rider.outfit), "surprises are complete outfits")
	for i in 20: main.ui.wardrobe.wear(w.new_face())
	w.wear({"hair": {"model": "bun", "colors": ["2b56c8"]}, "eyes": {"colors": ["c8302c"]}, "glasses": {"model": "half"}, "jersey": {"pattern": "hoops"}, "shoes": {"model": "lace", "colors": ["ffd23e"]}})
	w.done.pressed.emit()
	check(not w.visible and main.ui.menu.visible, "the outfit menu closes")


## Tape and bottles: the way of the winding along the bar, and bottles that fit into every frame.
func _extras() -> void:
	for id: String in BikeKit.BIKES:
		for light: String in ["", "light/"]:
			var mesh: Mesh = load("res://models/%s%s_body.res" % [light, id])
			var off := 0          # where one winding ends and the next begins they cannot agree
			var all := 0
			var turns := Vector2(INF, -INF)
			for s in mesh.get_surface_count():
				if mesh.surface_get_name(s) != "line": continue
				var a := mesh.surface_get_arrays(s)
				for i in a[Mesh.ARRAY_TEX_UV].size():
					var at: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
					turns = Vector2(minf(turns.x, at.y), maxf(turns.y, at.y))
					all += 1
					if absf(angle_difference(at.y * TAU, a[Mesh.ARRAY_TEX_UV2][i].angle())) > 0.2 * TAU: off += 1
			check(turns.y - turns.x > 10.0 and off < all * 0.04, "%s%s: the tape's pattern follows its winding (%.0f turns, %.1f %% off)" % [light, id, turns.y - turns.x, 100.0 * off / all])
		for m: String in RiderKit.WEAR.bottle:
			var r := Cyclist.new(id, "woman", {"bottle": {"model": m, "two": true}})
			root.add_child(r)
			var bottles := r.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("bottle"))
			if m == "none":
				check(bottles.is_empty(), "%s: no bottle, no cage" % id)
				r.free()
				continue
			var body: Mesh = load("res://models/%s_body.res" % id)
			var points: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
			for k in 2:
				var b: MeshInstance3D = bottles[k]
				for s in 3: for v: Vector3 in b.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]: points[k].append(b.transform * v)
			var inside := 0          # points of the bike within a bottle, but for the cage's strip
			for s in body.get_surface_count():
				for v: Vector3 in body.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					for b: MeshInstance3D in bottles:
						var q: Vector3 = b.transform.affine_inverse() * v
						if q.y > 0.0 and q.y < 0.19 and Vector2(q.x, q.z).length() < 0.034: inside += 1
			var close := INF
			for v in points[0]:
				var q: Vector3 = bottles[1].transform.affine_inverse() * v
				close = minf(close, Vector2(maxf(Vector2(q.x, q.z).length() - 0.036, 0.0), maxf(-q.y, 0.0)).length())
			check(inside == 0 and close > 0.008, "%s: two bottles of the kind %s have room (%.0f mm between them)" % [id, m, close * 1000])
			r.free()
	var plain := Cyclist.new("cross")
	var own: ShaderMaterial = null
	for s in plain.get_child(0).mesh.get_surface_count(): if plain.get_child(0).mesh.surface_get_name(s) == "orange_tape": own = plain.get_child(0).get_surface_override_material(s)
	check(own.shader == Cyclist.CEL and own.get_shader_parameter("col") == Color("ff6a2b"), "without a choice the tape stays as the bike came")
	plain.free()


func _run() -> void:
	for id: String in BikeKit.BIKES: _bike(id)
	_extras()
	_colours()
	for who: String in RiderKit.RIDERS:
		_rider(who)
		_clothes(who)
		_face(who)
		for id: String in BikeKit.BIKES: _fit(who, id)

	var path := "user://settings.cfg"
	var old := FileAccess.get_file_as_bytes(path)
	var had := FileAccess.file_exists(path)
	if had: DirAccess.remove_absolute(path)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.rider.bike == "road" and main.ui.bikes.size() == BikeKit.BIKES.size() and main.ui.bikes.values().all(func(b: Button) -> bool: return b.icon != null), "starts on the road bike and offers every bike")
	main.ui.bikes.cross.pressed.emit()
	await process_frame
	check(main.rider.bike == "cross" and main.ui.bikes.cross.button_pressed and not main.ui.bikes.road.button_pressed, "the menu changes the bike")
	check(main.rider.who == "woman" and main.ui.figures.item_count == RiderKit.RIDERS.size(), "starts with the woman and offers every rider")
	main.ui.figures.select(1)
	main.ui.figures.item_selected.emit(1)
	await process_frame
	check(main.rider.who == "man" and main.rider.bike == "cross" and main.ui.figures.get_selected_metadata() == "man", "the menu changes the rider and keeps the bike")
	await _wardrobe(main)
	main.view = "first"
	main.start_ride()
	await process_frame
	await process_frame
	check(is_equal_approx(main.engine.mass, main.ui.weight.value + BikeKit.BIKES.cross.mass), "the ride uses that bike's weight")
	var fast := {}
	for id: String in BikeKit.BIKES:      # ten minutes at 200 W on the flat
		var e := RideEngine.new()
		e.mass = 75.0 + BikeKit.BIKES[id].mass
		e.air = BikeKit.BIKES[id].get("air", 1.0)
		for i in 600: e.step(200.0, 0.0, 1.0)
		fast[id] = e.speed * 3.6
	check(fast.aero > fast.road + 0.3 and fast.aero < fast.road + 1.0 and fast.touring < fast.road - 0.3 and fast.future > fast.aero and fast.future < fast.road + 1.5 and fast.touring > fast.road - 2.0, "the bikes differ, but not much: %s km/h" % ", ".join(fast.keys().map(func(k: String) -> String: return "%s %.1f" % [k, fast[k]])))
	check(main.rider.body.all(func(n: Node3D) -> bool: return not n.visible), "first person hides the rider's body on it")
	main.free()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.rider.bike == "cross" and main.ui.bikes.cross.button_pressed and not main.ui.bikes.road.button_pressed, "the bike is remembered")
	check(main.rider.who == "man" and main.ui.figures.get_selected_metadata() == "man", "the rider is remembered")
	check(main.rider.outfit.shoes.model == "lace" and main.rider.outfit.jersey.pattern == "hoops" and RiderKit.colour(main.rider.outfit, "shoes", 0) == Color("ffd23e"), "the outfit is remembered")
	check(main.rider.outfit.hair.model == "bun" and main.rider.outfit.glasses.model == "half" and RiderKit.natural("man", "hair", main.rider.outfit) == Color("2b56c8") and main.rider.outfit.eyes.colors == ["c8302c"], "hair, eyes and glasses are remembered")
	main.ui.rider_name.text = "Somebody else"
	main._add_profile()
	check(main.rider.outfit == RiderKit.outfit(), "a new rider starts in the team kit")
	main._switch_profile(0)
	check(main.rider.outfit.shoes.model == "lace", "every rider has an outfit of their own")
	main.set_outfit({})
	for who: String in RiderKit.RIDERS:
		for id: String in BikeKit.BIKES:
			main.set_rider(id, who)
			var ok: bool = main.rider.bike == id and main.rider.who == who
			for view: String in main.VIEWS:
				var far := view != "first"
				main.rider.set_first_person(not far)
				ok = ok and main.rider.body.all(func(n: Node3D) -> bool: return n.visible == far) and main.rider.head.visible == far
			check(ok, "%s on the %s bike: right parts shown in every view" % [who, id])
	main.free()
	var c := ConfigFile.new()
	c.set_value("rider", "bike", "gone")
	c.set_value("rider", "figure", "gone")
	c.save(path)
	check(RiderKit.outfit("gone") == RiderKit.outfit() and RiderKit.outfit({"helmet": {"model": "gone", "colors": [3, "x"]}, "jersey": 5, "shoes": {"colors": "x"}, "hair": {"model": "gone", "colors": 7}, "eyes": "blue", "glasses": {"model": 3}}) == RiderKit.outfit(), "an outfit that makes no sense becomes the team kit")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.rider.bike == "road" and main.rider.who == "woman", "an unknown bike or rider in the settings falls back to the first")
	check(main.rider.outfit == RiderKit.outfit(), "settings from before the outfits start in the team kit")
	main.free()
	if had: FileAccess.open(path, FileAccess.WRITE).store_buffer(old)
	else: DirAccess.remove_absolute(path)
	await process_frame
	print("\n%s" % ("ALL PASSED" if failed == 0 else "%d FAILED" % failed))
	quit(1 if failed else 0)

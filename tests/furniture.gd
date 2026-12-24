extends SceneTree
## Checks the street furniture: every kind builds, has its true size, stays cheap and faces outwards. No internet.
var bad := 0

# kind -> [height, width (x), depth (z), most triangles], metres
const SIZE := {
	gas_lamp = [4.6, 0.55, 0.55, 150], gas_old = [4.1, 0.52, 0.52, 150], gas_bent = [4.9, 0.55, 1.4, 150], gas_row = [5.0, 0.32, 1.7, 150],
	lamp = [5.0, 0.68, 0.68, 150], lamp_tall = [9.0, 0.32, 1.55, 150], bus_pole = [3.0, 0.75, 0.12, 150], tram_pole = [3.45, 1.1, 0.16, 150],
	shelter = [2.55, 4.0, 1.75, 500], tram_shelter = [2.8, 6.4, 1.9, 500], bench = [0.88, 1.8, 0.6, 200], bin = [1.18, 0.43, 0.45, 150],
	traffic_light = [3.58, 0.32, 0.55, 150], ped_light = [3.0, 0.27, 0.43, 150], bollard = [0.97, 0.12, 0.12, 150], ad_column = [3.56, 1.6, 1.6, 500],
	post_box = [1.47, 0.54, 0.44, 200], bike_rack = [0.83, 1.86, 0.86, 200], guidepost = [2.75, 1.75, 0.1, 150], info_board = [2.16, 1.56, 0.26, 200],
	hydrant = [1.02, 0.42, 0.26, 150], cabinet = [1.35, 1.28, 0.44, 200], recycling = [1.66, 4.16, 1.22, 200], charging = [1.58, 0.44, 0.41, 200],
	parcel_locker = [2.12, 2.7, 0.86, 200], flagpole = [8.05, 1.2, 0.25, 150], vending = [1.72, 0.9, 0.38, 200], picnic_table = [0.77, 1.8, 2.0, 200], phone = [2.24, 0.62, 0.52, 200],
	cafe_table = [0.83, 1.61, 0.64, 350], cafe_parasol = [2.62, 2.3, 2.3, 600], bar_table = [1.25, 0.72, 0.7, 260], planter = [0.87, 0.97, 0.39, 420], menu_board = [0.94, 0.52, 0.4, 100], market_stall = [2.67, 3.0, 2.2, 700],
	kiosk_front = [1.35, 1.26, 0.68, 300], flower_stand = [0.93, 1.5, 0.7, 1500], fruit_stand = [0.98, 1.4, 0.8, 700], bicycle = [1.02, 0.6, 1.7, 450], scooter = [1.16, 0.46, 1.11, 200]}
const LOOSE := ["flower_stand", "fruit_stand", "bicycle", "scooter"]      # they only stand on the ground


func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good: bad += 1


func _init() -> void:
	ok("%d kinds, a size known for each" % Furniture.KINDS.size(), Furniture.KINDS.size() == 40 and SIZE.size() == 40 and Array(Furniture.KINDS).all(func(k: String) -> bool: return SIZE.has(k)))
	ok("the four gas lamps keep their places", Furniture.KINDS[0] == "gas_lamp" and Furniture.KINDS.slice(26, 29) == PackedStringArray(["gas_old", "gas_bent", "gas_row"]))
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: Furniture.mesh(i % Furniture.KINDS.size()), Furniture.KINDS.size() * 4)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for i in Furniture.KINDS.size():
		_check(i, Furniture.KINDS[i])
	var alike := 0
	var most := 0
	for i in Furniture.KINDS.size():
		var seen := {}
		for look in Furniture.looks(i):
			var a := Furniture.mesh(i, look).surface_get_arrays(0)
			most = maxi(most, (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
			var key := hash([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_COLOR]])
			if seen.has(key): alike += 1
			seen[key] = true
	ok("the looks of a kind differ (%d alike), the heaviest has %d triangles" % [alike, most], alike == 0 and most < 2200)
	print("OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


func _check(i: int, id: String) -> void:
	var m := Furniture.mesh(i)
	var want: Array = SIZE[id]
	if m == null or m.get_surface_count() != 1:
		ok("%s is one surface" % id, false)
		return
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var f: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var box := m.get_aabb()
	var tris := f.size() / 3
	ok("%s: %.2f m tall, %.2f wide, %.2f deep, %d triangles" % [id, box.end.y, box.size.x, box.size.z, tris],
		absf(box.end.y - want[0]) < 0.08 and absf(box.size.x - want[1]) < 0.08 and absf(box.size.z - want[2]) < 0.08 and tris > 20 and tris <= want[3])
	var clean := n.size() == v.size() and c.size() == v.size()
	for k in v.size():
		clean = clean and v[k].is_finite() and n[k].is_finite() and absf(n[k].length() - 1.0) < 0.02
	var out := true                       # winding agrees with the normals
	for t in range(0, f.size(), 3):
		var w := (v[f[t + 2]] - v[f[t]]).cross(v[f[t + 1]] - v[f[t]])
		out = out and w.length() > 1e-9 and w.dot(n[f[t]] + n[f[t + 1]] + n[f[t + 2]]) > 0.0
	ok("%s: sound normals, colours and faces, foot in the ground, made once" % id, clean and out and absf(box.position.y + (0.0 if id in LOOSE else 0.4)) < (0.09 if id in LOOSE else 0.02) and Furniture.mesh(i) == m)

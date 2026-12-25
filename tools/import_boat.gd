extends SceneTree
## Turns the CAD meshes of a small boat (one binary STL per part, in mm) into models/vehicles/NAME.res and NAME_far.res.
##   godot --headless --path . -s tools/import_boat.gd -- sailboat STL_DIR
## The source is art/boats/make.py with the parts it writes for Claude's 3D Builds; axes there: x = left, y = back, z = up, z = 0 at the water.

const Kit := preload("res://tools/vehicle_kit.gd")
const Cad := preload("res://tools/cad_mesh.gd")
const S := Vehicles.Stuff
const RAIL := Color("dfe3e6")
const PANE := Color("2f4d69")
## part: [colour, what it is made of, how far the surface may be off in mm close by and far away (0: left out there), takes part in the ink line]
const BOATS := {
	"sailboat": {
		"hull": [Color("f4f5f2"), S.HULL, 5.0, 12.0, true], "boot": [Color.WHITE, S.STRIPE, 6.0, 0.0, false], "line": [Color.WHITE, S.STRIPE, 6.0, 12.0, false],
		"planks": [Color("cfae7e"), S.FIXED, 7.0, 30.0, false], "cabin": [Color("f7f7f4"), S.FIXED, 9.0, 40.0, true], "panes": [PANE, S.CABIN, 7.0, 40.0, false],
		"skylight": [Color("3b5a76"), S.CABIN, 5.0, 0.0, false], "seats": [Color("b98f60"), S.FIXED, 5.0, 40.0, false], "mast": [Color("c9ced6"), S.FIXED, 9.0, 40.0, true],
		"cover": [Color.WHITE, S.PAINT, 7.0, 40.0, true], "hood": [Color.WHITE, S.PAINT, 16.0, 40.0, true], "genoa": [Color("f1efe4"), S.FIXED, 8.0, 40.0, true],
		"rails": [RAIL, S.FIXED, 9.0, 0.0, false], "wires": [Color("7b848f"), S.FIXED, 5.0, 0.0, false], "fenders": [Color("f0eee4"), S.FIXED, 24.0, 0.0, true],
		"helm": [Color("9a6c45"), S.FIXED, 8.0, 0.0, true], "rudder": [Color("f2f3f0"), S.FIXED, 5.0, 0.0, true], "motor": [Color("2b3340"), S.FIXED, 8.0, 40.0, true]},
	"motorboat": {
		"hull": [Color("f4f5f2"), S.HULL, 5.0, 12.0, true], "boot": [Color.WHITE, S.STRIPE, 6.0, 0.0, false], "line": [Color.WHITE, S.STRIPE, 6.0, 12.0, false],
		"guard": [Color("6a707b"), S.FIXED, 14.0, 0.0, false], "planks": [Color("ddd6c4"), S.FIXED, 7.0, 25.0, false], "cabin": [Color("f7f7f4"), S.FIXED, 9.0, 30.0, true],
		"panes": [PANE, S.CABIN, 5.0, 30.0, false], "posts": [Color("f7f7f4"), S.FIXED, 9.0, 40.0, false], "top": [Color("f7f7f4"), S.FIXED, 12.0, 40.0, true],
		"mast": [RAIL, S.FIXED, 9.0, 0.0, true], "pads": [Color("e8dfcb"), S.FIXED, 7.0, 40.0, true], "seats": [Color.WHITE, S.PAINT, 12.0, 40.0, true],
		"chests": [Color("c3a57a"), S.FIXED, 5.0, 30.0, false], "platform": [Color("b98f60"), S.FIXED, 7.0, 40.0, true], "door": [Color("3b5a76"), S.CABIN, 5.0, 30.0, false],
		"rails": [RAIL, S.FIXED, 9.0, 0.0, false], "fenders": [Color("f0eee4"), S.FIXED, 24.0, 0.0, true]},
}


func _init() -> void:
	var what := OS.get_cmdline_user_args()[0]
	var dir := OS.get_cmdline_user_args()[1]
	var line := what
	var ends := Vector2(INF, -INF)
	for fine: bool in [true, false]:
		var k := Kit.new()
		for part: String in BOATS[what]:
			var look: Array = BOATS[what][part]
			var error: float = look[2 if fine else 3]
			if error == 0.0: continue
			var d: Variant = Cad.load_stl(dir.path_join(part + ".stl"), Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO), error)
			if d == null:
				quit(1)
				return
			_add(k, d, look)
		if fine:                           # the middle of its length lies at the origin
			for v in k._verts: ends = Vector2(minf(ends.x, v.z), maxf(ends.y, v.z))
		for i in k._verts.size(): k._verts[i].z -= (ends.x + ends.y) / 2.0
		var mesh := k.mesh()
		ResourceSaver.save(mesh, "res://models/vehicles/%s%s.res" % [what, "" if fine else "_far"], ResourceSaver.FLAG_COMPRESS)
		line += "   %d triangles" % (mesh.surface_get_array_index_len(0) / 3)
	print(line + "   %.2f m long" % (ends.y - ends.x))
	quit()


func _add(k: Kit, d: Array, look: Array) -> void:
	var base := k._verts.size()
	var verts: PackedVector3Array = d[0]
	var idx: PackedInt32Array = d[3]
	k._verts.append_array(verts)
	k._norms.append_array(d[1])
	for i in verts.size():
		k._tones.append(look[0])
		k._codes.append(Vector2(look[1], 0.0))
		k._hubs.append(Vector2.ZERO)
		k._solid.append(1 if look[4] else 0)
	for t in range(0, idx.size(), 3):
		if maxf(verts[idx[t]].y, maxf(verts[idx[t + 1]].y, verts[idx[t + 2]].y)) < -0.12: continue      # under water
		for c in 3: k._idx.append(base + idx[t + c])

class_name LightClock extends MeshInstance3D
## The clock on the shaft of the Rheinturm: 39 portholes one above the other that light up to show the time of day.
## From the top: tens of hours (2), hours (9), tens of minutes (5), minutes (9), tens of seconds (5), seconds (9); between hours,
## minutes and seconds a red lamp that always burns. In a group the lamps fill up from below.
## Order and number of the lamps after descriptions of the tower, the red lamps between them and the size estimated.

const GROUPS := [2, 9, 0, 5, 9, 0, 5, 9]      # 0: the red lamp
const TOP := 143.0
const STEP := 2.45
const WAY := Vector2(0.62, -0.78)             # towards the old town

const CODE := "shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
uniform int digits[8];
global uniform float lamps;
varying float burns;
varying float red;
varying vec2 spot;
void vertex() {
	int group = int(COLOR.r * 255.0 + 0.5);
	int place = int(COLOR.g * 255.0 + 0.5);
	red = COLOR.b;
	burns = max(red, place < digits[group] ? 1.0 : 0.0);
	spot = UV;
	// from far away the lamps are drawn larger, or nobody could read the time
	float far = distance((MODEL_MATRIX * vec4(0.0, 100.0, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD);
	vec2 size = clamp(vec2(far * 0.0034, far * 0.0018), vec2(0.62), vec2(2.4, 1.08));
	VERTEX += NORMAL.zyx * vec3(1.0, 0.0, -1.0) * UV.x * size.x + vec3(0.0, UV.y * size.y, 0.0);
}
void fragment() {
	float r = length(spot);
	if (r > 1.0) discard;
	vec3 lit = mix(vec3(1.0, 0.95, 0.62), vec3(1.0, 0.30, 0.20), red);
	vec3 off = mix(vec3(0.20, 0.24, 0.28), vec3(0.03, 0.04, 0.07), lamps);
	ALBEDO = mix(off, lit * (r < 0.72 ? 1.25 : 0.95), burns) * (r > 0.88 && burns < 0.5 ? 0.6 : 1.0);
}
"

static var _shape: ArrayMesh
var _paint := ShaderMaterial.new()
var _shown := -1


func _init() -> void:
	name = "clock"
	mesh = shape()
	_paint.shader = Shader.new()
	_paint.shader.code = CODE
	set_surface_override_material(0, _paint)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 3.0
	show_time(Time.get_time_dict_from_system())


func _process(_dt: float) -> void:
	show_time(Time.get_time_dict_from_system())


func show_time(t: Dictionary) -> void:
	var now: int = t.hour * 3600 + t.minute * 60 + t.second
	if now == _shown: return
	_shown = now
	_paint.set_shader_parameter("digits", digits(t.hour, t.minute, t.second))


## How many lamps burn in each group.
static func digits(hour: int, minute: int, second: int) -> PackedInt32Array:
	return PackedInt32Array([hour / 10, hour % 10, 0, minute / 10, minute % 10, 0, second / 10, second % 10])


static func shape() -> ArrayMesh:
	if _shape: return _shape
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var y := TOP
	for g in GROUPS.size():
		for i in maxi(GROUPS[g], 1):
			var r := lerpf(8.5, 4.6, clampf((y - 16.0) / 129.0, 0.0, 1.0)) + 0.32
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				v.append(Vector3(WAY.x * r, y, WAY.y * r))
				n.append(Vector3(WAY.x, 0, WAY.y).normalized())
				c.append(Color8(g, GROUPS[g] - 1 - i if GROUPS[g] > 0 else 0, 0 if GROUPS[g] > 0 else 255))
				uv.append(corner)
			y -= STEP
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	_shape = ArrayMesh.new()
	_shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _shape

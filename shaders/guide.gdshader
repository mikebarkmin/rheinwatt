shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform vec3 sun_light;
// The thin lines that lead the rider. They lie on streets whose surface is a few centimetres higher or lower in places,
// so every point moves a little towards the camera: it stays in the same place of the picture, but in front of the asphalt.
void vertex() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX = mix(VERTEX, eye, 0.045);
}
void fragment() { ALBEDO = COLOR.rgb * sun_light; }

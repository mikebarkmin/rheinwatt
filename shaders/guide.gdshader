shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform vec3 sun_light;
uniform float here = 0.0;         // metres ridden
// The thin lines that lead the rider. They lie on streets whose surface is a few centimetres higher or lower in places,
// so every point moves a little towards the camera: it stays in the same place of the picture, but in front of the asphalt.
void vertex() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX = mix(VERTEX, eye, 0.045);
}
void fragment() {
	// only what lies right ahead: where the ride comes by here once more later, its lines would cross these
	float ahead = UV.x - here;
	if (ahead < -14.0 || ahead > 95.0 - 25.0 * fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.99, 78.23))) * 43758.5)) discard;
	ALBEDO = COLOR.rgb * sun_light;
}

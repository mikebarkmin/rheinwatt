shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// What the lamps of a car throw in front of it, and a halo round each lamp. UV2: the corner of a halo, 0 for the light on the road.

global uniform float lamps;
global uniform float wet;
uniform float strength = 1.0;
varying flat float halo;
varying float facing;

void vertex() {
	halo = step(0.001, dot(UV2, UV2));
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	facing = clamp(dot(normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(-v.xyz)), 0.0, 1.0);
	v.xyz -= normalize(v.xyz) * (halo > 0.5 ? 0.25 : 0.05);
	v.xy += UV2;
	POSITION = PROJECTION_MATRIX * v;
	if (lamps < 0.02) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float a;
	if (halo > 0.5) {
		float d = length(UV * 2.0 - 1.0);
		a = (pow(max(1.0 - d, 0.0), 2.0) * 0.55 + (1.0 - smoothstep(0.30, 0.34, d)) * 0.18) * smoothstep(0.1, 0.7, facing);
	} else {
		float wide = mix(0.30, 1.0, smoothstep(0.0, 0.75, UV.y));
		float x = abs(UV.x * 2.0 - 1.0) / wide;
		float edge = (1.0 - smoothstep(0.62, 1.0, x)) * smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
		a = (edge * 0.6 + smoothstep(0.42, 0.50, edge) * 0.4) * 0.17 * (1.0 + 0.6 * wet);
	}
	ALBEDO = vec3(1.0, 0.93, 0.76) * a * strength * lamps;
}

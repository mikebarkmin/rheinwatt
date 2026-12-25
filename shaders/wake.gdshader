shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled, specular_disabled;
// White water round a ship under way: waves that spread from the bow, foam along the hull, churned water behind the screws.
// A flat sheet; local z points ahead.

global uniform vec3 sun_light;
global uniform vec3 sun_dim;
uniform vec2 size = vec2(47.0, 5.5);      // half the length and half the width of the ship
uniform float speed = 4.5;
varying vec2 at;

float hash(vec2 p) { p = mod(p, 1024.0); return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = VERTEX.xz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * 0.992, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	c.z = near.z / near.w * c.w;
	POSITION = c;
}

void fragment() {
	float x = abs(at.x);
	float back = size.x - 2.5 - at.y;                  // metres behind the bow
	vec2 still = vec2(at.x, at.y + TIME * speed);      // a place in the water, not on the ship
	float n = vn(still * vec2(0.55, 0.22)) * 0.6 + vn(still * vec2(1.3, 0.7) + TIME * 0.3) * 0.4;
	float foam = 0.0;
	float sheen = 0.0;
	// the bow wave, and four fainter ones that follow
	for (int i = 0; i < 5; i++) {
		float b = back - float(i) * 11.0;
		if (b < 0.0) continue;
		float line = size.y * min(1.0, sqrt(b / 9.0)) + b * 0.20;
		float wide = 0.35 + b * (i == 0 ? 0.020 : 0.026);
		float d = abs(x - line - 0.4);
		float fade = exp(-b * (i == 0 ? 0.016 : 0.028));
		foam = max(foam, (1.0 - smoothstep(0.0, wide, d)) * fade * (i == 0 ? 1.35 : 0.75 - float(i) * 0.06));
		sheen = max(sheen, (1.0 - smoothstep(wide, wide * 3.0, d)) * fade);
	}
	if (back > 0.0 && back < size.x * 2.0) foam = max(foam, (1.0 - smoothstep(0.0, 0.9, x - size.y)) * 0.62);
	float astern = -size.x + 2.0 - at.y;
	if (astern > 0.0) {
		float w = size.y * 0.62 + astern * 0.055;
		float in_ = 1.0 - smoothstep(w * 0.55, w, x);
		foam = max(foam, in_ * exp(-astern * 0.020) * 0.98);
		sheen = max(sheen, in_ * exp(-astern * 0.006));
	}
	float white = smoothstep(0.47, 0.51, foam * (0.24 + 1.15 * n));
	float pale = smoothstep(0.24, 0.28, max(foam * 0.7, sheen * 0.75) * (0.45 + 0.8 * n));
	float far = (1.0 - smoothstep(20.0, 26.0, x)) * smoothstep(-size.x - 150.0, -size.x - 110.0, at.y);
	ALBEDO = mix(vec3(0.36, 0.66, 0.86), vec3(0.93, 0.97, 1.0), white);
	ALPHA = max(white * 0.95, pale * 0.45) * far;
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += mix(vec3(0.62, 0.68, 0.86) * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, smoothstep(0.42, 0.58, ATTENUATION));
	else DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * ATTENUATION;
}

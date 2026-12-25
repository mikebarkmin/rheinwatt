shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, fog_disabled, shadows_disabled;
// The city beyond the detailed land: painted ground, houses and trees, fading into the haze.
// Houses: UV counts window bays along and storeys up the wall, COLOR.a = kind of windows / 15, see Horizon.Panes.
uniform sampler2D overview : source_color, filter_linear;
uniform bool ground = false;
uniform bool trees = false;
uniform float near = 474.0;     // the detailed land reaches this far
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float lamps;
global uniform float autumn;
global uniform float snow;
global uniform float wet;
global uniform float bare;
global uniform float spring;
global uniform float frost;
varying flat float luck;
global uniform float haze_air;    // the same haze as the environment and the landmarks
global uniform vec4 haze_paint : source_color;
uniform vec3 shade = vec3(0.60, 0.62, 0.84);
varying vec2 camera_offset;
varying float dist;

// How much of a pixel w wide the windows cover: x in bays, each with a pane of width p in its middle.
float panes(float x, float p, float w) {
	float a = x - w * 0.5 + (p - 1.0) * 0.5;
	float b = a + w;
	return (floor(b) * p + min(fract(b), p) - floor(a) * p - min(fract(a), p)) / w;
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	camera_offset = trees ? MODEL_MATRIX[3].xz - CAMERA_POSITION_WORLD.xz : w.xz;
	dist = length(w);
	luck = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 0.5), vec2(12.99, 78.23))) * 4375.85);
}
void fragment() {
	if (length(camera_offset) < near) discard;
	vec3 c = ground ? texture(overview, UV).rgb : COLOR.rgb;
	vec3 glow = vec3(0.0);
	if (!ground && !trees) {
		int kind = int(COLOR.a * 15.0 + 0.5);
		if (kind > 0) {
			vec2 part = kind == 1 ? vec2(0.40, 0.46) : kind == 2 ? vec2(0.40, 0.62) : kind == 3 ? vec2(0.86, 0.46) : kind == 4 ? vec2(0.90, 0.74) : vec2(0.30, 0.66);
			vec2 w = max(fwidth(UV), vec2(0.001));
			float glass = clamp(panes(UV.x, part.x, w.x), 0.0, 1.0) * clamp(panes(UV.y - 0.06, part.y, w.y), 0.0, 1.0) * step(0.0, UV.y);
			// panes are not all alike: the sky in some, a curtain in others
			float odd = fract(sin(dot(floor(UV), vec2(12.7, 78.2)) + COLOR.r * 90.0) * 437.5);
			vec3 pane = mix(vec3(0.20, 0.29, 0.44), vec3(0.42, 0.60, 0.76), step(0.72, odd) * step(w.x, 0.5));
			if (fract(odd * 91.7) < 0.42 * lamps) glow = vec3(1.0, 0.76, 0.42) * glass * 0.85;
			c = mix(c, pane, glass * 0.92);
			if (kind == 2) c = mix(c, c * 0.86, step(0.0, UV.y) * (1.0 - smoothstep(0.9, 0.9 + w.y, UV.y)));     // a darker ground floor
		}
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	if (trees) {
		vec3 leaf = luck < 0.36 ? vec3(0.88, 0.60, 0.10) : luck < 0.62 ? vec3(0.84, 0.38, 0.08) : luck < 0.80 ? vec3(0.66, 0.18, 0.10) : c * vec3(1.35, 1.0, 0.7);
		if (COLOR.a > 0.7) {            // the others are firs and pines
			c = mix(c, leaf * (0.86 + 0.28 * fract(luck * 7.3)), autumn);
			c = mix(c, c * vec3(1.35, 1.12, 0.75), spring * 0.6);
			c = mix(c, vec3(0.47, 0.42, 0.42) * (0.9 + 0.25 * luck), bare);
			c = mix(c, vec3(0.80, 0.83, 0.88), snow * bare * 0.55 * smoothstep(0.1, 0.8, up));
		} else c = mix(c, vec3(0.92, 0.95, 1.0), snow * 0.8 * smoothstep(0.42, 0.50, up));
	} else if (ground) {
		float green = smoothstep(0.02, 0.10, c.g - max(c.r, c.b));
		c = mix(c, c * vec3(1.30, 0.98, 0.74), autumn * 0.5 * green);
		c = mix(c, mix(c, vec3(0.80, 0.84, 0.84), 0.38), frost * green);
		float sea = step(c.r * 1.7, c.b) * step(c.g * 1.12, c.b);
		c = mix(c, mix(c, vec3(0.90, 0.94, 1.0), 0.86), snow * (1.0 - sea));
	} else if (up > 0.35) c = mix(c, vec3(0.90, 0.94, 1.0), snow * 0.9);
	c *= 1.0 - 0.15 * wet;
	float h = 1.0 - exp(-dist / haze_air);
	ALBEDO = c * (1.0 - h);
	EMISSION = haze_paint.rgb * h + glow * (1.0 - h);
	ROUGHNESS = 1.0;
}
void light() {
	float d = dot(NORMAL, LIGHT);
	vec3 dark = trees ? vec3(0.50, 0.66, 0.80) : shade;
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += mix(dark * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, smoothstep(0.05, 0.12, d)) + (trees ? sun_light * vec3(0.26, 0.20, 0.02) * smoothstep(0.66, 0.72, d) : vec3(0.0));
}

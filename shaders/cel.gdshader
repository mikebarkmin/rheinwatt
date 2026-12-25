shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Two-tone anime shading. Ground and trees have their own, see ground.gdshader and tree.gdshader.
uniform vec4 col : source_color = vec4(1.0);
uniform vec3 shade = vec3(0.50, 0.52, 0.80);
uniform float rim = 0.0;
uniform float cut = 0.08;
uniform float gloss = 0.0;      // hard white highlight: paint, helmet, hair
uniform float leafy = 0.0;      // breaks the shadow edge into leaf-like dabs
uniform float sunny = 0.0;      // third, brighter tone facing the sun
uniform bool vertex_colors = false;
uniform bool textured = false;
uniform vec3 panes = vec3(-1.0);     // vertex colour of windows with light behind them after dark
uniform float backlight = 0.0;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float lamps;
global uniform float autumn;    // see scripts/weather.gd
global uniform float snow;
global uniform float frost;
uniform int kind = 0;       // what the seasons do to it: 3 grass, 4 flowers, 5 things that stand outside
global uniform vec4 haze_paint : source_color;      // for scripts/landmarks.gd
uniform float loose = 0.0;      // hanging hair: how far its tips fly, in metres
uniform float beat = 0.0;       // where the wave that runs down the hair is
vec3 blown(vec3 p) {           // from the knot outwards; it rises at least as much as it goes aside, so it stays off the shoulders
	float far = max(length(p) - 0.07, 0.0);
	float side = sin(beat - far * 16.0);
	float lift = abs(side) + 0.35 * (1.0 + sin(beat * 0.6 - far * 11.0));
	return p + loose * min(far * far * 30.0, 1.0) * vec3(side, lift * 0.75, lift * 0.65);
}
varying vec3 local;

float hash(vec2 p) { p = mod(p, 1024.0); return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// The promenade by the Rhine: bands of pale and of blue-grey stone that run along the river in waves. p: city metres. As in waves.gdshaderinc; no include here, because scripts/rider_kit.gd makes its shaders from this text.
vec3 waves(vec2 p) {
	float along = dot(p, vec2(-0.26, 0.966));
	float across = dot(p, vec2(0.966, 0.26)) + 0.85 * sin(along * 0.62) + 0.25 * sin(along * 0.21 + 1.0);
	float band = abs(fract(across / 3.4) - 0.5) * 2.0;
	float soft = clamp(fwidth(across) * 0.8, 0.02, 1.0);
	float dark = smoothstep(0.5 - soft, 0.5 + soft, band);
	vec3 c = mix(vec3(0.87, 0.83, 0.75), vec3(0.52, 0.58, 0.66), dark * mix(1.0, 0.8, soft));
	vec2 cell = vec2(across * 4.0, along * 4.0);
	float close = 1.0 - smoothstep(0.10, 0.35, fwidth(cell.y));
	return c * (1.0 + (hash(floor(cell)) - 0.5) * 0.10 * close);
}
void vertex() { local = VERTEX; if (kind == 4) VERTEX *= 1.0 - step(0.3, max(autumn, max(snow, frost))); if (loose > 0.0) VERTEX = blown(VERTEX); }
void fragment() {
	vec3 c = col.rgb;
	if (textured) c = texture(tex, UV).rgb;
	if (vertex_colors) c *= COLOR.rgb;
	if (vertex_colors && kind == 5 && abs(COLOR.a - 0.992) < 0.002) c = waves(local.xz + vec2(1413.18, 1289.86));      // the quay counts from its own middle, see Landmarks.SITES.rheinufer
	if (vertex_colors && abs(COLOR.a - 0.9686) < 0.0015) c = mix(c, vec3(0.13, 0.27, 0.13), max(snow, frost));      // Goods._planter: no blossoms in winter
	if (kind == 3) c = mix(c, vec3(0.62, 0.70, 0.52), frost * 0.6);
	if (autumn + snow > 0.0) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		if (kind == 3) c = mix(c, vec3(0.62, 0.56, 0.28), autumn * 0.5);
		if (kind > 0) {
			c = mix(c, vec3(0.92, 0.95, 1.0), snow * smoothstep(0.42, 0.50, up + (vn(local.xz * 2.0) - 0.5) * 0.4) * (kind == 3 ? 0.4 : 1.0));
			if (kind == 3) c = mix(c, vec3(0.80, 0.82, 0.80), snow * 0.72);
			if (leafy > 0.0 && kind == 5) {            // hedges and bushes: dull in winter, and snow lies in their leaves too
				float lies = smoothstep(0.46, 0.56, vn(local.xz * 2.3 + local.y * 1.7) * 0.6 + vn(local.zy * 5.0) * 0.3 + up * 0.25);
				c = mix(mix(c, vec3(dot(c, vec3(0.3, 0.55, 0.15))) * vec3(0.78, 0.92, 0.86), snow * 0.6), vec3(0.92, 0.95, 1.0), snow * lies * step(-0.3, up));
			}
		}
	}
	if (leafy > 0.0) {
		vec3 j = vec3(vn(local.xy * 3.4 + local.z), vn(local.zy * 3.4 + 7.0), vn(local.xz * 3.4 + 13.0)) - 0.5;
		NORMAL = normalize(NORMAL + j * leafy);
	}
	if (vertex_colors && lamps > 0.0 && distance(COLOR.rgb, vec3(1.0, 0.941, 0.741)) < 0.03) {
		EMISSION = vec3(1.0, 0.80, 0.48) * lamps;
		c *= 1.0 - 0.85 * lamps;
	}      // Furniture.BULB
	if (vertex_colors && lamps > 0.0 && distance(COLOR.rgb, vec3(0.184, 0.420, 1.0)) < 0.02) {      // LandmarksWest.BLUE
		EMISSION = vec3(0.10, 0.34, 1.5) * lamps;
		c *= 1.0 - 0.9 * lamps;
	}
	if (vertex_colors && lamps > 0.0 && distance(COLOR.rgb, panes) < 0.02) EMISSION = vec3(0.95, 0.80, 0.50) * lamps;
	if (backlight > 0.0) {          // the bike computer: light behind its screen from the evening on
		float on = smoothstep(0.2, 0.42, lamps) * backlight;
		EMISSION = c * on;
		c *= 1.0 - on;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {       // street lamps and the bicycle's own: a warm pool with a soft edge in two steps
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float nl = dot(NORMAL, LIGHT);
		float shadow = smoothstep(0.42, 0.58, ATTENUATION);
		float lit = smoothstep(cut - 0.015, cut + 0.015, nl) * shadow;
		float r = rim * smoothstep(0.66, 0.70, 1.0 - max(dot(NORMAL, VIEW), 0.0)) * lit;
		float shine = gloss * smoothstep(0.955, 0.965, dot(NORMAL, normalize(LIGHT + VIEW))) * lit;
		DIFFUSE_LIGHT += mix(shade * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit) + vec3(r * 0.5) * sun_light + vec3(0.30, 0.24, 0.02) * sunny * smoothstep(0.70, 0.72, nl) * lit * sun_light;
		SPECULAR_LIGHT += vec3(shine) * sun_light;
	}
}

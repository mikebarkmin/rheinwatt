shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Two-tone anime shading. Terrain and road pass their map position in UV.
uniform vec4 col : source_color = vec4(1.0);
uniform vec3 shade = vec3(0.50, 0.52, 0.80);
uniform float rim = 0.0;
uniform float cut = 0.08;
uniform float gloss = 0.0;      // hard white highlight: paint, helmet, hair
uniform float leafy = 0.0;      // breaks the shadow edge into leaf-like dabs
uniform float sunny = 0.0;      // third, brighter tone facing the sun
uniform bool patches = false;
uniform bool asphalt = false;
uniform bool vertex_colors = false;
uniform bool textured = false;
uniform vec3 panes = vec3(-1.0);     // vertex colour of windows with light behind them after dark
uniform float backlight = 0.0;
uniform bool verge = false;    // the strip between a road and the land takes the land's colours
uniform bool painted = false;  // terrain with a ground picture from the map
uniform sampler2D ground : source_color, filter_linear, repeat_disable;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float lamps;
global uniform float autumn;    // see scripts/weather.gd
global uniform float snow;
global uniform float wet;
global uniform vec4 haze_paint : source_color;
uniform int kind = 0;       // what the seasons do to it: 1 leaves, 2 needles, 3 grass, 4 flowers, 5 things that stand outside
varying flat float luck;     // of each tree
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
// The promenade by the Rhine: bands of pale and of blue-grey stone that run along the river in waves.
vec3 waves(vec3 c, vec2 p) {
	float along = dot(p, vec2(-0.26, 0.966));
	float across = dot(p, vec2(0.966, 0.26)) + 0.85 * sin(along * 0.62) + 0.25 * sin(along * 0.21 + 1.0);
	float band = abs(fract(across / 3.4) - 0.5) * 2.0;
	float soft = clamp(fwidth(across) * 0.8, 0.02, 1.0);
	float dark = smoothstep(0.5 - soft, 0.5 + soft, band);
	c = mix(vec3(0.87, 0.83, 0.75), vec3(0.52, 0.58, 0.66), dark * mix(1.0, 0.8, soft));
	vec2 cell = vec2(across * 4.0, along * 4.0);
	float close = 1.0 - smoothstep(0.10, 0.35, fwidth(cell.y));
	return c * (1.0 + (hash(floor(cell)) - 0.5) * 0.10 * close);
}
// Small stones laid in rows, each a little different.
vec3 setts(vec3 c, vec2 p) {
	vec2 q = p * vec2(3.2, 4.4);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 f = abs(fract(q) - 0.5);
	float close = 1.0 - smoothstep(0.10, 0.40, max(fwidth(q.x), fwidth(q.y)));
	float gap = smoothstep(0.40, 0.44, max(f.x, f.y));
	return c * (0.93 + 0.10 * (hash(floor(q)) - 0.3) * close - 0.16 * gap * close);
}
void vertex() { local = VERTEX; luck = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 0.5), vec2(12.99, 78.23))) * 4375.85); if (kind == 4) VERTEX *= 1.0 - step(0.3, max(autumn, snow)); if (loose > 0.0) VERTEX = blown(VERTEX); }
void fragment() {
	vec3 c = col.rgb;
	if (textured) c = texture(tex, UV).rgb;
	if (vertex_colors) c *= COLOR.rgb;
	if (patches) {
		float n = vn(UV * 0.16) * 0.65 + vn(UV * 0.7) * 0.25 + vn(UV * 3.0) * 0.10;
		c = mix(c, c * vec3(0.66, 0.86, 0.62), smoothstep(0.50, 0.515, n));
		c = mix(c, c * vec3(1.35, 1.14, 0.9), 1.0 - smoothstep(0.33, 0.345, n));
	}
	float lake = 0.0;
	if (painted) {
		// brushed, hard edges: wobble the lookup, then blend only across the pixel borders
		vec2 p = local.xz * 2.0 + (vec2(vn(UV * 1.7), vn(UV * 1.7 + 31.0)) - 0.5) * 1.1 - 0.5;
		vec2 w = clamp(fwidth(local.xz * 2.0), 0.02, 1.0);
		vec4 g = texture(ground, (floor(p) + clamp((fract(p) - 0.5) / w + 0.5, 0.0, 1.0) + 0.5) / 192.0);
		vec3 told = g.rgb / max(g.a, 0.01) * (1.0 - 0.05 * smoothstep(0.52, 0.54, vn(UV * 0.5)));
		if (abs(g.a * 255.0 - 252.0) < 0.1) {  // parking bays
			float angle = radians(round(g.b * 255.0));
			float d = dot(UV, vec2(cos(angle), sin(angle)));
			float stripe = abs(mod(d + 1.3, 2.6) - 1.3);
			float blur = max(0.01, fwidth(d) * 0.5);
			float ink = (1.0 - smoothstep(0.07 - blur, 0.07 + blur, stripe)) * min(1.0, 0.1 / blur);
			told = mix(vec3(told.rg, told.g * 1.1), vec3(0.86), ink);
		} else if (g.a > 0.955 && g.a < 0.985) {      // a field: drilled rows close by, the tracks of the tractor further off
			float way = (floor(g.a * 255.0 + 0.5) - 244.0) * 0.4488;      // the direction of its longest edge, see OsmLand
			float across = dot(UV, vec2(cos(way), sin(way)));
			across += (vn(UV * 0.08) - 0.5) * 1.5;
			float fine = fwidth(across);
			told *= 1.0 - 0.16 * smoothstep(0.50, 0.56, fract(across / 0.62)) * (1.0 - smoothstep(0.10, 0.28, fine));
			float track = abs(abs(fract(across / 21.0) - 0.5) * 21.0 - 0.95);
			told *= 1.0 - 0.24 * (1.0 - smoothstep(0.20, 0.26, track)) * (1.0 - smoothstep(0.3, 1.2, fine));
			told *= 1.0 + 0.08 * (smoothstep(0.55, 0.57, vn(UV * 0.035)) - smoothstep(0.60, 0.62, vn(UV * 0.05 + 9.0)));
		}
		if (abs(g.a * 255.0 - 253.0) < 0.1) told = waves(told, UV);
		else if (abs(g.a * 255.0 - 254.0) < 0.1) told = setts(told, UV);
		if (g.a > 0.923 && g.a < 0.951) {      // fleece over young vegetables: long sheets with soil between them
			float way = (floor(g.a * 255.0 + 0.5) - 236.0) * 0.4488;
			float across = dot(UV, vec2(cos(way), sin(way)));
			float fine = clamp(fwidth(across) / 2.6, 0.0, 1.0);
			float gap = mix(smoothstep(0.80, 0.82, fract(across / 2.6)), 0.2, smoothstep(0.1, 0.5, fine));
			told *= 1.0 - 0.07 * smoothstep(0.50, 0.53, vn(vec2(across * 0.9, dot(UV, vec2(-sin(way), cos(way))) * 0.25)));
			told = mix(told, vec3(0.60, 0.48, 0.35), gap);
		}
		float sheet = smoothstep(0.68, 0.74, g.a) * (1.0 - smoothstep(0.84, 0.90, g.a));
		if (sheet > 0.0) {       // water: drifting patches and hard white glints
			vec2 flow = UV * vec2(0.10, 0.16) + TIME * vec2(0.05, 0.03);
			float swell = vn(flow * 1.3) * 0.6 + vn(flow * 4.0 - TIME * 0.12) * 0.4;
			vec3 sea = mix(vec3(0.075, 0.32, 0.60), vec3(0.12, 0.45, 0.72), smoothstep(0.47, 0.50, swell));
			float glint = smoothstep(0.70, 0.73, vn(vec2(UV.x * 0.5, UV.y * 1.6) + TIME * vec2(0.25, 0.1)) * 0.7 + vn(UV * 1.9 - TIME * 0.2) * 0.3);
			told = mix(told, sea + vec3(0.45) * glint, sheet);
			lake = sheet * smoothstep(0.4, 0.6, g.a);
		}
		c = mix(c, told, smoothstep(0.4, 0.6, g.a));
	}
	if (verge) c *= 1.0 - 0.05 * smoothstep(0.52, 0.54, vn(UV * 0.5));
	if (vertex_colors && COLOR.a < 0.998 && (asphalt || kind == 5)) {
		if (asphalt && COLOR.a > 0.994) c = setts(c, UV);
		else c = waves(c, asphalt ? UV : local.xz + vec2(1413.18, 1289.86));      // the quay counts from its own middle, see Landmarks.SITES.rheinufer
	}
	if (asphalt) {
		float n = vn(UV * 0.45) * 0.6 + vn(UV * 2.1) * 0.4;
		c *= 1.0 - 0.07 * smoothstep(0.56, 0.58, n) + 0.05 * (1.0 - smoothstep(0.36, 0.38, n));
		float near = 1.0 - smoothstep(6.0, 16.0, -VERTEX.z);
		c *= 1.0 - 0.16 * near * smoothstep(0.80, 0.84, vn(UV * 26.0));
	}
	if (autumn + snow + wet > 0.0) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		bool land = patches || painted || verge;
		if (kind == 1) {          // each tree in its own colour, some still green
			vec3 leaf = luck < 0.36 ? vec3(0.88, 0.60, 0.10) : luck < 0.62 ? vec3(0.84, 0.38, 0.08) : luck < 0.80 ? vec3(0.66, 0.18, 0.10) : c * vec3(1.35, 1.0, 0.7);
			c = mix(c, leaf * (0.86 + 0.28 * fract(luck * 7.3)), autumn);
			c = mix(c, vec3(0.70, 0.56, 0.50) * (0.9 + 0.25 * luck), smoothstep(0.0, 0.5, snow) * 0.96);
		}
		if (kind == 3) c = mix(c, vec3(0.62, 0.56, 0.28), autumn * 0.5);
		if (land) {
			float green = smoothstep(0.02, 0.10, c.g - max(c.r, c.b)) * (1.0 - lake);
			c = mix(c, c * vec3(1.35, 0.98, 0.72), autumn * 0.6 * green);
			float close = 1.0 - smoothstep(14.0, 30.0, -VERTEX.z);
			float fallen = smoothstep(0.70, 0.73, vn(UV * 9.0)) * smoothstep(0.45, 0.60, vn(UV * 0.22 + 5.0)) * green * close;      // fallen leaves in drifts
			c = mix(c, vn(UV * 5.0 + 40.0) > 0.5 ? vec3(0.80, 0.46, 0.10) : vec3(0.66, 0.30, 0.10), autumn * fallen);
			float cover = smoothstep(0.30, 0.34, vn(UV * 0.35) * 0.55 + vn(UV * 2.3) * 0.25 + snow * 0.42) * (1.0 - lake);
			c = mix(c, vec3(0.90, 0.94, 1.0) * (1.0 - 0.05 * smoothstep(0.52, 0.54, vn(UV * 0.4))), snow * cover);
			c *= 1.0 - 0.18 * wet * (1.0 - lake);
		} else if (asphalt) {
			float drift = vn(UV * vec2(0.55, 0.5)) * 0.6 + vn(UV * 1.9 + 3.0) * 0.4;
			c = mix(c, vec3(0.86, 0.90, 0.97), snow * 0.9 * smoothstep(0.62, 0.65, drift));      // swept and salted, but not everywhere
			c *= 1.0 - 0.30 * wet;
			float pool = smoothstep(0.63, 0.65, vn(UV * 0.28 + 11.0) * 0.7 + vn(UV * 1.1) * 0.3) * step(0.9, up) * wet;
			vec2 q = UV * 1.7;                              // rings of the drops
			vec2 cell = floor(q);
			float beat2 = fract(TIME * 0.9 + hash(cell));
			float ring = abs(length(fract(q) - 0.5 - (vec2(hash(cell + 7.0), hash(cell + 13.0)) - 0.5) * 0.4) - beat2 * 0.3);
			float rings = (1.0 - smoothstep(0.012, 0.03, ring)) * (1.0 - beat2) * (1.0 - smoothstep(8.0, 20.0, -VERTEX.z));
			c = mix(c, mix(vec3(0.20, 0.24, 0.34), haze_paint.rgb, 0.45), pool * 0.75) + vec3(0.25) * rings * wet * sun_light;
		} else if (kind > 0) {
			c = mix(c, vec3(0.92, 0.95, 1.0), snow * smoothstep(0.42, 0.50, up + (vn(local.xz * 2.0) - 0.5) * 0.4) * (kind == 3 ? 0.4 : 1.0));
			if (kind == 3) c = mix(c, vec3(0.80, 0.82, 0.80), snow * 0.55);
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

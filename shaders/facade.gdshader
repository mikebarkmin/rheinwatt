shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// Buildings: paint from the vertex colour; windows, doors, tiles and ink lines are drawn here.
// Vertex colour alpha = Houses.Look / 255. Opaque (1.0) is a plain wall as OsmLand builds it:
// UV = metres along / up the wall, UV2 = size of the wall (negative: a wall without windows).
// For the other looks see the top of scripts/houses.gd.
uniform float far_limit = 0.0;
varying vec2 camera_offset;
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float lamps;
global uniform float snow;
global uniform float wet;
global uniform float bare;       // winter
uniform vec3 shade = vec3(0.56, 0.58, 0.82);
varying flat vec2 size;      // of the wall, in metres
varying flat vec4 info;     // random 0..1, storey height, 1 door + 2 shop front, height of the gable
varying flat float look;
varying flat float bits;    // 1 brick, 2 blank, 4 front
varying flat vec3 face;
varying vec3 at;
varying flat vec4 skin;     // colour of frames and stucco; the first eight bits of Houses.Trait
varying flat vec3 count;    // windows side by side (0: as usual), their share of the wall (0: as usual), 1: broader than high

const vec3 INK = vec3(0.012, 0.010, 0.030);
const vec3 GLASS = vec3(0.20, 0.33, 0.52);
const vec3 SHINE = vec3(0.46, 0.66, 0.86);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float box(vec2 p, vec2 lo, vec2 hi, vec2 w) {
	vec2 a = smoothstep(lo - w, lo + w, p) * (1.0 - smoothstep(hi - w, hi + w, p));
	return a.x * a.y;
}
// An opening round x = 0. arch: 0 straight, 1 round, 2 pointed.
float hole(vec2 p, float hw, float lo, float hi, int arch, vec2 w) {
	float x = abs(p.x);
	float r = hw * float(arch);
	float rise = arch == 2 ? hw * 1.732 : r;
	float dy = max(p.y - hi + rise, 0.0);
	float half_w = arch == 0 ? hw : sqrt(max(r * r - dy * dy, 0.0)) - (r - hw);
	return (1.0 - smoothstep(half_w - w.x, half_w + w.x, x)) * smoothstep(lo - w.y, lo + w.y, p.y) * (1.0 - smoothstep(hi - w.y, hi + w.y, p.y));
}
// A thin line at x = 0 that fades instead of flickering when it gets thinner than a pixel.
float line(float x, float hw, float w) { return (1.0 - smoothstep(hw, hw + w * 1.5, abs(x))) * min(1.0, hw / max(w, 1e-4) * 1.4); }
float every(float x, float step_w, float hw, float w) { return line((fract(x / step_w + 0.5) - 0.5) * step_w, hw, w) * (1.0 - smoothstep(0.15, 0.4, w / step_w)); }
// Light behind a window: brighter than any paint, so that the end of fragment() can tell it.
vec3 lit_up(vec3 c, float luck, float share) {
	float on = step(fract(luck * 91.7), share * lamps);
	return mix(c, vec3(2.0) + mix(vec3(1.0, 0.72, 0.36), vec3(1.0, 0.86, 0.60), fract(luck * 37.3)) * (0.55 + 0.45 * fract(luck * 13.1)), on);
}
bool has(int flags, int bit) { return (flags & bit) != 0; }

vec3 glass(vec2 p, vec2 w, float luck) {
	float s = box(p + vec2(p.y * 0.35, 0.0), vec2(0.15, 0.35), vec2(0.5, 1.5), w) * step(0.35, luck);
	return mix(GLASS * (0.85 + 0.35 * luck), SHINE, s);
}

vec3 facade(vec3 c, vec2 uv, vec2 w, int style) {
	float sh = max(info.y, 1.0);
	float seed = info.x;
	vec2 wall = size;
	if (style == 27) {  // steel storage tanks
		float seam = every(uv.y, 2.4, 0.045, w.y);
		float band = 1.0 - smoothstep(0.11, 0.18 + w.y, abs(uv.y - wall.y + 0.38));
		float base = 1.0 - smoothstep(0.35, 0.5, uv.y);
		return mix(c * (1.0 - seam * 0.22), vec3(0.22, 0.29, 0.34), max(band, base));
	}
	if (style == 28) {  // tall industrial halls
		c *= 1.0 - 0.16 * every(uv.x, 0.55, 0.06, w.x);
		c *= 1.0 - 0.26 * every(uv.x, 6.0, 0.12, w.x);
		float strip = 1.0 - smoothstep(0.56, 0.66 + w.y, abs(uv.y - wall.y + 2.1));
		if (!has(int(bits), 2)) c = mix(c, GLASS, strip * (1.0 - every(uv.x, 1.5, 0.055, w.x)));
		return mix(c, c * 0.66, 1.0 - smoothstep(0.7, 0.85, uv.y));
	}
	bool brick = has(int(bits), 1);
	bool front = has(int(bits), 4);
	float gable = info.w;
	float far = smoothstep(0.35, 1.1, max(w.x, w.y));     // windows melt away before they flicker
	vec3 paint = c;
	vec3 trim = skin.rgb;
	int traits = int(skin.a);
	int tone = traits & 7;                                // of the ground floor
	int shutters = (traits >> 4) & 3;
	bool timber = has(traits, 64);
	bool old_house = style == 11 || style == 25 || style == 26;
	if (old_house && tone > 0 && uv.y < sh - 0.1) {
		vec3 stone = tone == 1 ? vec3(0.66, 0.66, 0.67) : (tone == 2 ? vec3(0.79, 0.68, 0.50) : (tone == 3 ? vec3(0.30, 0.32, 0.36) : (tone == 4 ? vec3(0.95, 0.94, 0.92) : (tone == 6 ? vec3(0.52, 0.28, 0.22) : c * 0.84))));
		c = stone;
		brick = brick && tone == 5 || tone == 6;
	}
	if (timber && uv.y > (style == 26 ? sh : wall.y - sh * 0.4)) {
		if (brick) c = vec3(0.96, 0.95, 0.91);
		brick = false;
	}
	paint = c;

	if (style == 29) {                                   // a garden hut of boards
		c *= 1.0 - 0.2 * every(uv.x, 0.16, 0.012, w.x);
		vec3 light = mix(c, vec3(0.95, 0.93, 0.88), 0.75);
		vec2 q = vec2(uv.x - wall.x * (seed > 0.5 ? 0.3 : 0.7), uv.y);
		vec2 r = vec2(uv.x - wall.x * (seed > 0.5 ? 0.7 : 0.3), uv.y);
		bool blind = has(int(bits), 2);
		bool entry = mod(info.z, 2.0) > 0.5;
		if (!entry) r.x = uv.x - wall.x * 0.5;
		if (entry && wall.x > 1.8) {
			c = mix(c, light, box(q, vec2(-0.52, -1.0), vec2(0.52, 2.0), w));
			vec3 leaf = seed < 0.35 ? vec3(0.25, 0.42, 0.32) : (seed < 0.7 ? vec3(0.36, 0.25, 0.18) : vec3(0.27, 0.38, 0.50));
			c = mix(c, mix(leaf, GLASS, box(q, vec2(-0.25, 1.15), vec2(0.25, 1.7), w)), box(q, vec2(-0.42, 0.05), vec2(0.42, 1.9), w));
		}
		if (!blind && wall.x > (entry ? 2.6 : 1.7) && wall.y > 1.7) {
			c = mix(c, light, box(r, vec2(-0.58, 0.85), vec2(0.58, 1.75), w));
			c = mix(c, mix(glass(r - vec2(0.0, 0.7), w, seed), light, line(r.x, 0.03, w.x)), box(r, vec2(-0.48, 0.95), vec2(0.48, 1.65), w));
		}
		return c * (1.0 - 0.25 * (1.0 - smoothstep(0.15, 0.2, uv.y)));
	}
	if (style == 31) {                                   // a kiosk or pavilion: glass between slim posts under a broad fascia
		float top = min(wall.y - 0.45, 3.4);
		float bays = max(1.0, floor(wall.x / 1.9));
		float bw = wall.x / bays;
		float k = floor(uv.x / bw);
		vec2 q = vec2(uv.x - (k + 0.5) * bw, uv.y);
		bool shut = has(int(bits), 2) || wall.x < 1.2 || hash(vec2(k, seed * 31.0)) < 0.25;
		float open = box(q, vec2(-bw * 0.5 + 0.09, 0.32), vec2(bw * 0.5 - 0.09, top), w);
		vec3 dark = vec3(0.24, 0.27, 0.31);
		vec3 inside = mix(glass(q, w, hash(vec2(k, seed))), vec3(0.93, 0.82, 0.60), 0.35 * (1.0 - smoothstep(0.6, 1.6, q.y)));
		if (!shut) c = mix(mix(c, dark, box(vec2(0.0, uv.y), vec2(-1.0, 0.22), vec2(1.0, top + 0.08), w)), inside, open);
		else c = mix(c, c * 0.84, open);
		if (mod(info.z, 2.0) > 0.5 && k == floor(seed * bays)) {
			c = mix(c, dark, box(q, vec2(-0.58, -1.0), vec2(0.58, 2.25), w));
			c = mix(c, mix(GLASS, SHINE, 0.35), box(abs(q), vec2(0.03, -1.0), vec2(0.5, 2.15), w));
		}
		return c;
	}

	if (brick) {
		vec2 b = vec2(uv.x / 0.44, uv.y / 0.15);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		float luck = hash(floor(b) + seed * 91.0);
		vec2 f = fract(b);
		float near = 1.0 - smoothstep(0.02, 0.055, w.y);
		float in_brick = smoothstep(0.05, 0.12, f.x) * (1.0 - smoothstep(0.90, 0.97, f.x)) * smoothstep(0.08, 0.2, f.y) * (1.0 - smoothstep(0.82, 0.94, f.y));
		c *= 1.0 + near * in_brick * (step(0.86, luck) * 0.20 - step(luck, 0.16) * 0.17);
	}
	if (style == 17) {                                   // corrugated sheet, or brick bays
		if (!brick) c *= 1.0 - 0.13 * every(uv.x, 0.5, 0.11, w.x);
		else c *= 1.0 - 0.16 * every(uv.x, 5.0, 0.22, w.x);
	}
	if (style == 18 && has(traits, 128) && !brick) {      // blocks of tuff or sandstone
		vec2 b = vec2(uv.x / 0.8 + 0.5 * mod(floor(uv.y / 0.42), 2.0), uv.y / 0.42);
		c *= 1.0 + (hash(floor(b) + seed) - 0.5) * 0.22 * (1.0 - smoothstep(0.05, 0.3, w.y));
		c *= 1.0 - 0.14 * every(uv.y, 0.42, 0.018, w.y);
	}
	if (style == 30 && has(traits, 128)) {               // rubble
		float row = floor(uv.y / 0.36);
		vec2 b = vec2(uv.x / (0.5 + 0.25 * hash(vec2(row, 3.0))) + 0.37 * row, row);
		vec2 f = vec2(fract(b.x), fract(uv.y / 0.36));
		float near = 1.0 - smoothstep(0.04, 0.16, w.y);
		c *= 1.0 + (hash(floor(b) + seed) - 0.5) * 0.36 * (1.0 - smoothstep(0.1, 0.4, w.y));
		c *= 1.0 - 0.3 * near * (1.0 - smoothstep(0.04, 0.12, f.x) * smoothstep(0.05, 0.16, f.y));
		return c;
	}
	if (style == 30 && has(traits, 8)) {                 // a noise barrier: panels between posts of steel
		float down = wall.y - uv.y;
		float tone_p = hash(vec2(floor(uv.x / 4.0 + 0.5), seed * 17.0));
		c *= 0.95 + 0.09 * tone_p;
		c *= 1.0 - 0.16 * every(down, 1.0, 0.03, w.y);
		c *= 1.0 - 0.07 * every(down, 0.25, 0.03, w.y);
		c = mix(c, vec3(0.42, 0.45, 0.47), every(uv.x, 4.0, 0.1, w.x));
		return mix(c, c * 0.78, line(down - 0.08, 0.08, w.y));
	}
	if (style == 30 && has(traits, 16)) {                // a wall of concrete under a coping
		float down = wall.y - uv.y;
		c *= 1.0 - 0.16 * every(uv.x, 5.0, 0.025, w.x);
		c = mix(c, c * 1.1, 1.0 - smoothstep(0.16 - w.y, 0.16 + w.y, down));
		return c * (1.0 - 0.22 * line(down - 0.19, 0.03, w.y));
	}
	if (style != 15) c *= 1.0 - 0.2 * (1.0 - smoothstep(0.45 - w.y, 0.45 + w.y, uv.y));   // plinth
	if (has(int(bits), 2) || wall.x < 0.9) return c;

	if (style == 30) {                                   // an annex or a substation: closed walls, one door of steel
		if (mod(info.z, 2.0) > 0.5 && wall.x > 1.5 && wall.y > 2.0) {
			vec2 q = vec2(uv.x - clamp(wall.x * 0.5, 0.8, 2.0), uv.y);
			vec3 steel = seed < 0.5 ? vec3(0.52, 0.56, 0.60) : vec3(0.38, 0.47, 0.42);
			c = mix(c, steel * 0.6, box(q, vec2(-0.56, -1.0), vec2(0.56, 2.08), w));
			c = mix(c, steel * (1.0 - 0.25 * every(q.y, 0.12, 0.02, w.y) * step(1.4, q.y)), box(q, vec2(-0.48, -1.0), vec2(0.48, 2.0), w));
		}
		return mix(c, c * 0.88, line(wall.y - uv.y - 0.25, 0.04, w.y));
	}

	// what the windows of this style are like
	float pitch = 2.9, hw = 0.58, lo = 0.9, hi = 2.25, rim = 0.09;
	int arch = 0;
	float bars = 0.0;                                    // distance between glazing bars, 0: one in the middle
	float curtains = 0.45;
	vec3 frame = vec3(0.94);
	if (style == 11) {                                   // tall and narrow, or broad ones of three lights
		bool broad = seed > 0.55;
		pitch = broad ? 2.7 : 2.15; hw = broad ? 0.86 : 0.52; lo = 0.72; hi = sh - 0.72; rim = 0.14; frame = trim;
		if (broad) bars = 0.57;
	}
	else if (style == 25) { pitch = 2.6; hw = 0.72; lo = 0.85; hi = sh - 0.62; rim = 0.1; bars = 0.36; frame = trim; curtains = 0.3; }
	else if (style == 26) { pitch = 2.9; hw = 0.5; lo = 0.85; hi = min(2.1, sh - 0.4); rim = 0.09; bars = 0.5; frame = trim; curtains = 0.6; }
	else if (style == 12) { pitch = 3.0; hw = 0.72; lo = 0.88; hi = 2.3; }
	else if (style == 13) { pitch = 3.4; hw = 1.0; lo = 0.12; hi = 2.42; frame = vec3(0.22, 0.24, 0.28); rim = 0.07; }
	else if (style == 14) { pitch = 2.8; hw = 1.5; lo = 0.95; hi = sh - 0.75; rim = 0.0; frame = vec3(0.30, 0.33, 0.38); curtains = 0.12; }
	else if (style == 15) { pitch = 1.45; hw = 0.68; lo = 0.0; hi = sh - 0.75; rim = 0.0; frame = c; curtains = 0.08; }
	else if (style == 16) { pitch = 3.6; hw = 1.1; lo = 1.0; hi = 2.5; curtains = 0.1; }
	else if (style == 17) { pitch = 5.0; hw = 1.7; lo = max(wall.y - 1.9, 2.6); hi = lo + 1.1; bars = 0.85; frame = vec3(0.42, 0.47, 0.52); curtains = 0.0; }
	else if (style == 18) { pitch = 4.2; hw = clamp(wall.x * 0.1, 0.45, 0.85); lo = clamp(wall.y * 0.24, 1.6, 4.0); hi = max(lo + 2.0, min(wall.y - 1.0, lo + 9.0)); arch = 2; frame = trim; rim = 0.2; bars = 0.42; curtains = 0.0;
		if (has(traits, 8)) { arch = 1; hw = min(hw * 1.15, 0.95); hi = min(hi, lo + 5.0); }
		if (shutters > 0) { arch = 0; hi = min(hi, lo + 3.2); }
	}
	else if (style == 19) { pitch = 3.7; hw = 1.35; lo = 0.9; hi = sh - 0.65; bars = 0.9; curtains = 0.15; }
	else if (style == 21) { pitch = 2.7; hw = 0.62; lo = 0.35; hi = 2.4; curtains = 0.7; }
	else if (style == 22) { pitch = 3.3; hw = 1.2; lo = 0.95; hi = sh - 1.0; bars = 1.2; curtains = 0.3; }
	else if (style == 23) { pitch = 4.4; hw = 1.2; lo = 0.9; hi = sh - 0.7; arch = 1; bars = 0.6; frame = trim; rim = 0.16; curtains = 0.0; }
	else if (style == 24) { pitch = 3.2; hw = 0.85; lo = 0.5; hi = sh - 0.7; bars = 0.85; frame = vec3(0.32, 0.31, 0.30); curtains = 0.0; }

	if (style == 17 && brick && has(traits, 8)) { hw = 1.75; lo = clamp(wall.y * 0.3, 1.5, 3.6); hi = max(lo + 1.0, wall.y - 1.7); bars = 0.58; rim = 0.12; frame = vec3(0.36, 0.40, 0.44); }     // old works: high windows of steel
	float n = count.x > 0.5 ? count.x : max(1.0, floor((wall.x - 0.6) / pitch));
	pitch = wall.x / n;
	if (count.y > 0.5 && style != 18) {                  // measured
		hw = pitch * (0.1 + 0.05 * count.y);
		if (style == 11) bars = hw > 0.72 ? hw * 0.667 : 0.0;
		else if (bars > 0.0) bars = min(bars, hw);
	}
	if (style == 13 && uv.y < sh) lo = 0.7;              // no French windows in the ground
	if (count.z > 0.5 && lo < 1.2) { lo = max(lo, 0.95); hi = min(hi, lo + 1.25); }
	hw = min(hw, pitch * 0.5 - (style == 14 || style == 15 ? 0.035 : (wall.x < 1.6 ? 0.16 : 0.25)));
	if (style == 11 && n < 1.5 && wall.x > 1.6 && gable == 0.0) { hw = min(1.05, wall.x * 0.5 - 0.3); bars = 0.6; }     // the front of a bay
	if (style == 11 && has(traits, 8) && uv.y < sh) { arch = 1; hw = min(hw, 0.75); bars = 0.0; }
	float col = floor(uv.x / pitch);
	float fl = (style == 17 || style == 18) ? 0.0 : floor(uv.y / sh);
	vec2 p = vec2(uv.x - (col + 0.5) * pitch, uv.y - fl * sh);
	float luck = hash(vec2(col, fl) + seed * 57.0);
	float head = fl * sh + hi + (style == 17 ? 0.0 : 0.25);
	// is there still wall above the window?
	float over = abs(uv.x - p.x - wall.x * 0.5) + hw;
	float limit = wall.y + gable * (1.0 - min(1.0, 2.0 * over / wall.x));
	bool there = head < limit + 0.02 && hw > 0.2 && uv.y > 0.0;
	if (gable > 0.0 && fl * sh + lo > wall.y - 0.6 && style != 18) there = there && abs(p.x + pitch * 0.5) < wall.x;
	bool ground_floor = fl < 0.5 && uv.y > 0.0;
	bool shopping = info.z > 1.5 && ground_floor && wall.y > 2.9;
	float fill = 0.0;                                      // share of glass, for the distance
	vec3 tint = vec3(0.36, 0.48, 0.66);

	// bands and joints
	if (style == 17 && brick && has(traits, 8)) {        // concrete under the eaves and over the windows
		float down = wall.y - uv.y;
		c = mix(c, trim, 0.9 * max(line(down - 0.35, 0.35, w.y), line(uv.y - hi - 0.22, 0.16, w.y)));
	}
	if (style == 11) {
		bool ashlar = has(traits, 128) || tone == 1 || tone == 2;
		if (ground_floor && !brick || ashlar && !timber) {
			c *= 1.0 - (ground_floor ? 0.17 : 0.09) * every(uv.y, 0.46, 0.022, w.y) - 0.04;
			if (ashlar) {
				vec2 b = vec2(uv.x / 0.95 + 0.5 * mod(floor(uv.y / 0.46 + 0.5), 2.0), floor(uv.y / 0.46 + 0.5));
				c *= 1.0 + (hash(floor(b)) - 0.5) * 0.14 * (1.0 - smoothstep(0.05, 0.2, w.y));
			}
		}
		float order = fract(seed * 9.1);
		if (front && !timber && fl > 0.5) {
			if (brick && order < 0.55) c = mix(c, trim, 0.85 * max(line(p.y - lo + 0.02, 0.075, w.y), line(p.y - mix(lo, hi, 0.68), 0.075, w.y)));     // bands of pale stone
			else if (!brick && !ashlar && order < 0.4 && n > 2.5 && pitch * 0.5 - hw > 0.5) {      // pilasters
				float px = abs(abs(p.x) - pitch * 0.5);
				float post = 1.0 - smoothstep(0.15 - w.x, 0.15 + w.x, px);
				c = mix(c, trim, 0.9 * post);
				c *= 1.0 - 0.3 * line(px - 0.16, 0.018, w.x);
			}
		}
		if (front && wall.x > 6.0 && order > 0.6 && fl > 0.5) {      // corner stones
			float wide_q = 0.34 + 0.2 * mod(floor(uv.y / 0.5), 2.0);
			float from_edge = min(uv.x, wall.x - uv.x);
			c = mix(c, trim * (1.0 - 0.2 * every(uv.y, 0.5, 0.02, w.y)), 0.9 * (1.0 - smoothstep(wide_q - w.x, wide_q + w.x, from_edge)));
		}
		c = mix(c, trim, 0.8 * line(uv.y - fl * sh - 0.12, 0.09, w.y) * step(0.5, fl) * float(front));
	} else if (style == 25) {                              // courses of darker brick from window to window
		c *= 1.0 - 0.22 * box(vec2(0.0, p.y), vec2(-1.0, lo - 0.3), vec2(1.0, lo - 0.08), w);
		c *= 1.0 - 0.14 * box(vec2(0.0, p.y), vec2(-1.0, hi + 0.12), vec2(1.0, hi + 0.3), w);
	} else if (style == 14) {
		c = mix(c, frame, box(p, vec2(-9.0, lo), vec2(9.0, hi), w) * float(there));
	} else if (style == 15) {
		c = mix(vec3(0.33, 0.42, 0.52), c, 0.25);
	} else if (style == 22) {
		vec3 band = mix(vec3(0.45, 0.62, 0.70), vec3(0.70, 0.72, 0.55), step(0.5, seed));
		c = mix(c, band, 0.55 * box(vec2(0.0, p.y), vec2(-1.0, lo - 0.55), vec2(1.0, lo - 0.1), w) * float(there));
	} else if (style == 19 && there) {
		vec3 panel = seed < 0.34 ? vec3(0.62, 0.70, 0.52) : (seed < 0.67 ? vec3(0.80, 0.62, 0.38) : vec3(0.50, 0.64, 0.74));
		c = mix(c, panel, 0.6 * box(p, vec2(-hw, lo - 0.6), vec2(hw, lo), w));
	} else if (style == 18 && wall.x > 5.0) {
		c *= 1.0 - 0.22 * line(abs(p.x) - pitch * 0.5, 0.26, w.x) * step(uv.y, wall.y - 0.6);   // buttresses
	} else if (style == 24) {
		c *= 1.0 - 0.12 * line(abs(p.x) - pitch * 0.5 + 0.12, 0.05, w.x);
	}

	if (timber && uv.y > (style == 26 ? sh : wall.y - sh * 0.4)) {      // beams, more of them in the gable
		vec3 wood = style == 26 ? vec3(0.17, 0.13, 0.12) : vec3(0.24, 0.17, 0.15);
		vec2 q = vec2(p.x, uv.y - fl * sh);
		float beams = max(line(abs(q.x) - pitch * 0.5, 0.09, w.x), line(q.y - 0.1, 0.1, w.y));
		beams = max(beams, max(line(q.y - lo + 0.12, 0.07, w.y), line(abs(q.x) - hw - 0.17, 0.08, w.x)));
		float slant = abs(q.x) - hw - 0.2 - (pitch * 0.5 - hw - 0.2) * clamp(q.y / sh, 0.0, 1.0);
		beams = max(beams, line(slant, 0.08, w.x + w.y * 0.3) * step(hw + 0.2, abs(q.x)));
		c = mix(c, wood, beams * (1.0 - 0.6 * far));
	}

	vec3 plain = c;
	if (shopping) {
		// glass between piers, a stall riser below and a board for the name above
		float bays = max(1.0, floor(wall.x / 3.3));
		float bw = wall.x / bays;
		float k = floor(uv.x / bw);
		vec2 q = vec2(uv.x - (k + 0.5) * bw, uv.y);
		bool entry = k == floor(seed * bays);
		float taste = fract(seed * 5.7);
		vec3 dark = taste < 0.3 ? vec3(0.16, 0.17, 0.20) : (taste < 0.45 ? vec3(0.34, 0.24, 0.18) : (taste < 0.6 ? vec3(0.14, 0.28, 0.23) : (taste < 0.72 ? vec3(0.37, 0.13, 0.15) : (taste < 0.86 ? vec3(0.14, 0.21, 0.36) : vec3(0.80, 0.79, 0.76)))));
		float shop = box(q, vec2(-bw * 0.5 + 0.22, -1.0), vec2(bw * 0.5 - 0.22, 2.75), w);
		c = mix(c, dark, shop);
		float pane = box(q, vec2(-bw * 0.5 + 0.32, 0.45), vec2(bw * 0.5 - 0.32, 2.62), w);
		vec3 inside = mix(vec3(0.95, 0.80, 0.55), vec3(0.30, 0.40, 0.52), smoothstep(0.5, 1.7, q.y + 0.35 * hash(vec2(floor(q.x / 0.42), k + 3.0))));
		inside = mix(inside, SHINE, 0.8 * box(q + vec2(q.y * 0.5, 0.0), vec2(0.25, 0.4), vec2(0.8, 2.7), w));
		if (lamps > 0.0) inside = lit_up(inside, fract(seed * 7.7 + 0.13), 0.8);
		// what is for sale stands behind the glass
		float gx = floor(q.x / 0.36);
		float ware = hash(vec2(gx, k + 11.0 + seed * 40.0));
		float goods = box(vec2(q.x - (gx + 0.5) * 0.36, q.y), vec2(-0.15, 0.45), vec2(0.15, 0.62 + 0.5 * ware * ware), w) * step(0.2, ware) * (1.0 - smoothstep(0.08, 0.2, w.x));
		vec3 colour_g = 0.58 + 0.27 * cos(6.283 * (fract(ware * 7.3) + vec3(0.0, 0.33, 0.67)));
		inside = lamps > 0.0 ? mix(inside, inside * 0.55, goods) : mix(inside, colour_g, goods * 0.75);
		if (entry) {
			float door = box(q, vec2(-0.55, 0.08), vec2(0.55, 2.3), w);
			c = mix(c, inside, pane * (1.0 - box(q, vec2(-0.66, -1.0), vec2(0.66, 2.62), w)));
			c = mix(c, mix(GLASS, SHINE, 0.35), door);
			c = mix(c, vec3(0.9), box(q, vec2(0.40, 0.9), vec2(0.46, 1.4), w));
		} else {
			c = mix(c, inside, pane);
			c = mix(c, dark, line(q.x, 0.03, w.x) * pane);
		}
		c = mix(c, mix(dark, trim, 0.75), box(vec2(0.0, uv.y), vec2(-1.0, 2.88), vec2(1.0, min(3.55, sh + 0.5)), w));
		return mix(c, mix(plain, tint * 0.8, 0.5), far);
	}

	bool gate = false;
	bool rose = false;
	float door_at = floor(seed * n);
	if (style == 20) {                                     // garage doors side by side
		if (front && uv.y < 2.6) {
			float d = box(p, vec2(-min(1.25, pitch * 0.5 - 0.15), -1.0), vec2(min(1.25, pitch * 0.5 - 0.15), 2.1), w);
			vec3 paint_d = seed < 0.4 ? vec3(0.86) : (seed < 0.7 ? vec3(0.45, 0.50, 0.55) : vec3(0.42, 0.31, 0.24));
			c = mix(c, paint_d * (1.0 - 0.18 * every(uv.y, 0.35, 0.02, w.y)), d);
			c = mix(c, INK, 0.7 * clamp(box(p, vec2(-1.32, -1.0), vec2(1.32, 2.17), w) - d, 0.0, 1.0) * step(1.3, pitch * 0.5 - 0.1));
		}
		return c;
	}
	if (style == 17 && front && wall.y > 3.0) {        // one gate in every third bay
		gate = mod(col, 3.0) == floor(seed * 2.99) || n < 1.5;
		if (gate) {
			float gh = min(3.9, wall.y - 0.7);
			float g = box(p, vec2(-1.75, -1.0), vec2(1.75, gh), w);
			vec3 paint_g = seed < 0.5 ? vec3(0.42, 0.53, 0.62) : vec3(0.72, 0.70, 0.64);
			c = mix(c, INK, 0.7 * box(p, vec2(-1.85, -1.0), vec2(1.85, gh + 0.1), w));
			c = mix(c, paint_g * (1.0 - 0.22 * every(uv.y, 0.42, 0.025, w.y)), g);
			there = there && lo > gh + 0.2;
		}
	}
	if (style == 18 && gable > 0.0 && wall.x > 5.0) {   // the west front: portal and round window
		vec2 q = vec2(uv.x - wall.x * 0.5, uv.y);
		float pw = min(1.5, wall.x * 0.16);
		int pa = has(traits, 8) ? 1 : (shutters > 0 ? 0 : 2);
		float portal = hole(q, pw, -1.0, pw * (pa == 0 ? 2.2 : 3.2), pa, w);
		c = mix(c, trim, hole(q, pw + 0.3, -1.0, pw * (pa == 0 ? 2.2 : 3.2) + 0.5, pa, w));
		c = mix(c, vec3(0.30, 0.19, 0.13) * (1.0 - 0.3 * every(q.x, 0.4, 0.02, w.x)), portal);
		float ry = max(wall.y * 0.72, pw * 3.2 + 2.6);
		float rr = min(pa == 0 ? 0.7 : 1.6, wall.x * 0.14);
		float dist = length(q - vec2(0.0, ry));
		float ww = max(w.x, w.y);
		c = mix(c, trim, 1.0 - smoothstep(rr + 0.25 - ww, rr + 0.25 + ww, dist));
		float spoke = abs(sin(atan(q.y - ry, q.x) * 4.0)) * dist;
		c = mix(c, mix(trim, vec3(0.18, 0.24, 0.40), smoothstep(0.06, 0.06 + ww * 2.0, spoke)), 1.0 - smoothstep(rr - ww, rr + ww, dist));
		rose = true;
		there = there && abs(uv.x - p.x - wall.x * 0.5) > pw + hw + 0.5;
	}
	if (style == 26 && front && ground_floor && wall.x > 11.0 && col == mod(door_at + floor(n * 0.5), n)) {     // the way into the yard
		float gw = min(1.35, pitch * 0.5 - 0.1);
		float gh = min(2.6, sh + 0.4);
		c = mix(c, trim * 0.8, hole(p, gw + 0.12, -1.0, gh, 0, w));
		c = mix(c, (seed < 0.5 ? vec3(0.20, 0.40, 0.30) : vec3(0.42, 0.27, 0.17)) * (1.0 - 0.3 * every(p.x, 0.3, 0.015, w.x) - 0.3 * line(p.x, 0.03, w.x)), hole(p, gw, -1.0, gh - 0.12, 0, w));
		there = false;
	}
	if (mod(info.z, 2.0) > 0.5 && ground_floor && col == door_at && style != 17 && style != 18) {
		bool wide_door = style != 10 && style != 12 && style != 25 && style != 26;
		float dw = min(style == 11 ? 0.72 : (wide_door ? 1.1 : 0.52), pitch * 0.5 - 0.12);
		float dh = style == 11 ? min(3.0, sh - 0.5) : (style == 23 ? 3.2 : 2.2);
		int da = style == 11 && seed > 0.5 || style == 23 ? 1 : 0;
		vec3 wood = seed < 0.2 ? vec3(0.20, 0.34, 0.27) : (seed < 0.45 ? vec3(0.42, 0.25, 0.15) : (seed < 0.6 ? vec3(0.44, 0.15, 0.15) : (seed < 0.8 ? vec3(0.27, 0.34, 0.44) : vec3(0.86, 0.85, 0.82))));
		c = mix(c, frame * 0.96, hole(p, dw + 0.14, -1.0, dh + 0.14, da, w));
		float leaf = hole(p, dw, -1.0, dh, da, w);
		vec3 d = wood;
		if (wide_door && style != 11) d = mix(vec3(0.25, 0.27, 0.31), mix(GLASS, SHINE, 0.3), box(abs(p), vec2(0.08, -1.0), vec2(dw - 0.1, dh - 0.12), w));
		else {
			d = mix(d, GLASS * 1.1, box(p, vec2(-dw + 0.14, style == 11 ? dh - 0.7 : 1.25), vec2(style == 11 ? dw - 0.14 : 0.1, dh - 0.16), w));
			d = mix(d, wood * 0.62, line(p.x, 0.018, w.x) * float(style == 11));
			d = mix(d, wood * 0.72, box(abs(p), vec2(dw * 0.25, 0.25), vec2(dw * 0.75, 1.0), w) * float(style == 11));
			d = mix(d, vec3(0.92, 0.84, 0.6), box(p, vec2(dw - 0.14, 0.98), vec2(dw - 0.05, 1.12), w));
		}
		c = mix(c, d, leaf);
		there = false;
		if (!wide_door || style == 11) {                       // lamp, bells and the blue plate with the number
			float room = pitch * 0.5 - dw - 0.14;
			if (room > 0.24) {
				float side = dw + 0.14 + min(room * 0.5, 0.25);
				c = mix(c, vec3(0.72, 0.74, 0.76), box(p, vec2(side - 0.07, 1.25), vec2(side + 0.07, 1.55), w));
				c = mix(c, vec3(0.10, 0.22, 0.52), box(p, vec2(-side - 0.12, 1.72), vec2(-side + 0.12, 1.92), w));
				c = mix(c, vec3(0.95), box(p, vec2(-side - 0.05, 1.77), vec2(-side + 0.05, 1.87), w));
				if (fract(seed * 5.3) < 0.7) {
					float globe = length(p - vec2(side, 2.05));
					vec3 shine_l = lamps > 0.0 ? vec3(2.95, 2.75, 2.35) : vec3(0.96, 0.95, 0.90);
					c = mix(c, vec3(0.16, 0.17, 0.20), 1.0 - smoothstep(0.14 - w.x, 0.14 + w.x, globe));
					c = mix(c, shine_l, 1.0 - smoothstep(0.11 - w.x, 0.11 + w.x, globe));
				}
			}
		}
	}

	if (style == 12 && mod(info.z, 2.0) > 0.5 && col == door_at && n > 2.5 && uv.y > 2.45) {     // the stairs: windows half a storey higher, or glass bricks
		float upper = wall.y - 0.45;
		there = false;
		if (fract(seed * 6.3) < 0.35 && wall.y > 5.0) {
			float strip = box(vec2(p.x, uv.y), vec2(-0.5, 2.75), vec2(0.5, upper), w);
			vec3 bricks_g = mix(vec3(0.58, 0.71, 0.74), vec3(0.80, 0.88, 0.88), hash(floor(vec2(p.x + 0.5, uv.y) / 0.2) + seed));
			if (lamps > 0.0) bricks_g = lit_up(bricks_g, fract(seed * 3.1 + 0.4), 0.5) * 0.8;
			bricks_g = mix(bricks_g, bricks_g * 0.72, max(every(p.x + 0.5, 0.2, 0.014, w.x), every(uv.y, 0.2, 0.014, w.y)));
			c = mix(c, vec3(0.92), box(vec2(p.x, uv.y), vec2(-0.58, 2.67), vec2(0.58, upper + 0.08), w));
			c = mix(c, bricks_g, strip);
			fill = 0.35;
		} else {
			float half_up = floor((uv.y - sh * 0.5) / sh);
			vec2 q = vec2(p.x, uv.y - (half_up + 0.5) * sh);
			if ((half_up + 0.5) * sh + 2.1 < wall.y) {
				float luck_s = hash(vec2(half_up, seed * 71.0));
				vec3 pane_s = glass(q - vec2(0.0, 0.8), w, luck_s);
				if (lamps > 0.0) pane_s = lit_up(pane_s, luck_s, 0.35);
				pane_s = mix(pane_s, vec3(0.94), 1.0 - box(q, vec2(-0.37, 1.03), vec2(0.37, 1.87), w));
				c = mix(c, vec3(0.94), box(q, vec2(-0.52, 0.88), vec2(0.52, 2.02), w));
				c = mix(c, pane_s, box(q, vec2(-0.42, 0.98), vec2(0.42, 1.92), w));
				fill = 0.12;
			}
		}
	}
	if (there) {
		fill = clamp(2.0 * hw * (hi - lo) / (pitch * (style == 17 || style == 18 ? max(wall.y, 1.0) : sh)), 0.0, 0.9);
		float outer = rim > 0.0 ? hole(p, hw + rim, lo - rim, hi + rim, arch, w) : 0.0;
		float open = hole(p, hw, lo, hi, arch, w);
		vec2 g = p - vec2(0.0, lo);
		vec3 pane = glass(g, w, luck);
		if (old_house) pane = mix(pane, vec3(dot(pane, vec3(0.3, 0.5, 0.2))) * vec3(0.84, 0.94, 1.10), 0.62);      // greyer behind small panes
		// curtains or a blind let down a little
		if (luck < curtains) {
			float drawn = hash(vec2(luck, 3.0));
			float cloth = drawn < 0.5 ? smoothstep(hw * 0.55 - w.x, hw * 0.55 + w.x, abs(p.x)) : smoothstep(0.0, w.y * 2.0, p.y - mix(lo, hi, 0.35 + drawn * 0.6));
			pane = mix(pane, vec3(0.86, 0.84, 0.80), cloth * 0.85);
		}
		if (style == 18) pane = mix(vec3(0.20, 0.27, 0.42), vec3(0.45, 0.35, 0.42), step(0.62, hash(floor(p * vec2(2.4, 1.6)) + luck)));
		vec3 bar = frame;
		if (style == 11) bar = vec3(0.95);
		float cross_b = bars > 0.0 ? every(p.x + (mod(floor(hw * 2.0 / bars + 0.5), 2.0) > 0.5 ? bars * 0.5 : 0.0), bars, 0.03, w.x) : line(style == 12 ? p.x - hw * 0.3 : p.x, 0.035, w.x);
		if (style == 11 || style == 26) cross_b = max(cross_b, line(p.y - mix(lo, hi, 0.68), 0.04, w.y));
		if (style == 11) cross_b = max(cross_b, every(p.x, 0.29, 0.016, w.x) * step(mix(lo, hi, 0.68), p.y) * 0.8);     // small panes at the top
		if (style == 25) cross_b = max(cross_b, every(p.y - lo, (hi - lo) / 4.0, 0.025, w.y));
		if (style == 19 || style == 23 || style == 24) cross_b = max(cross_b, line(p.y - mix(lo, hi, 0.62), 0.03, w.y));
		if (style == 14 || style == 15) cross_b = 0.0;
		else cross_b = max(cross_b, 1.0 - hole(p, hw - 0.055, lo + 0.055, hi - 0.055, arch, w));
		pane = mix(pane, bar, cross_b);
		pane *= 1.0 - 0.28 * box(p, vec2(-hw, hi - 0.13), vec2(hw, hi + 0.5), w);         // shadow of the lintel
		if (lamps > 0.0) pane = mix(lit_up(pane, luck, style == 14 || style == 15 || style == 16 ? 0.30 : 0.46), pane * 0.8, cross_b);
		c = mix(c, frame, outer);
		c = mix(c, pane, open);
		if (shutters > 0 && old_house && hw + 0.62 < pitch * 0.5 + 0.12 && arch == 0) {
			vec3 leaf_c = shutters == 1 ? vec3(0.16, 0.42, 0.33) : (shutters == 2 ? vec3(0.90, 0.91, 0.92) : vec3(0.42, 0.27, 0.18));
			float leaf_w = min(0.46, pitch * 0.5 - hw - rim - 0.02);
			float leaf = box(vec2(abs(p.x), p.y), vec2(hw + rim, lo - 0.02), vec2(hw + rim + leaf_w, hi + 0.02), w);
			c = mix(c, leaf_c * (1.0 - 0.2 * every(p.y, 0.14, 0.02, w.y)), leaf);
			c = mix(c, leaf_c * 0.6, leaf * line(abs(p.x) - hw - rim - leaf_w, 0.03, w.x));
		}
		if (style == 11) {
			// a cornice over the window, sometimes a small pediment; both only on the street side
			float up = p.y - hi - rim;
			float deck = box(vec2(p.x, up), vec2(-hw - 0.26, 0.04), vec2(hw + 0.26, 0.18), w);
			if (fl > 0.5 && fl < 2.5 && seed > 0.45) deck = max(deck, box(vec2(p.x, up), vec2(-hw - 0.2, 0.1), vec2(hw + 0.2, 0.18 + 0.32 * max(0.0, 1.0 - abs(p.x) / (hw + 0.2))), w));
			if (front && !timber && arch == 0) c = mix(c, trim * 1.04, deck);
			else if (arch == 1) c = mix(c, trim * 1.04, box(vec2(p.x, up), vec2(-0.12 - 0.12 * clamp(up + 0.2, 0.0, 0.5), -0.2), vec2(0.12 + 0.12 * clamp(up + 0.2, 0.0, 0.5), 0.16), w));
			c = mix(c, paint * 0.62, line(up - 0.02, 0.022, w.y) * step(abs(p.x), hw + 0.26) * float(front && arch == 0));
		}
		if (style != 14 && style != 15 && style != 13 && style != 18) {
			float sill = box(p, vec2(-hw - 0.12, lo - rim - 0.12), vec2(hw + 0.12, lo - rim), w);
			c = mix(c, brick ? trim * 0.92 : paint * 0.72, sill);
		}
		if (style == 13 && fl > 0.5) {                        // French windows with a rail
			float rail = box(p, vec2(-hw, 0.1), vec2(hw, 1.05), w);
			c = mix(c, vec3(0.30, 0.33, 0.37), rail * max(0.25, max(every(p.x, 0.16, 0.018, w.x), line(p.y - 1.0, 0.04, w.y))));
		}
	}
	if (front && wall.x > 6.0 && wall.y > 5.0 && (style == 10 || style == 11 || style == 12 || style == 25)) {     // the pipe from the gutter
		float at_pipe = (seed < 0.5 ? uv.x : wall.x - uv.x) - 0.2;
		vec3 zinc = style == 11 && fract(seed * 4.1) < 0.3 ? vec3(0.42, 0.60, 0.53) : vec3(0.60, 0.63, 0.65);
		c = mix(c, zinc * (0.72 + 0.28 * smoothstep(-0.05, 0.03, at_pipe)) * (1.0 - 0.35 * every(uv.y, 2.1, 0.04, w.y)), line(at_pipe, 0.055, w.x));
	}
	if (style == 24) c = mix(c, trim, 0.7 * box(vec2(0.0, uv.y), vec2(-1.0, wall.y - 0.7), vec2(1.0, wall.y), w));
	if (style == 16 || style == 14) c = mix(c, plain * 0.86, 0.6 * line(wall.y - uv.y - 0.5, 0.05, w.y));
	c = mix(c, mix(plain, tint, fill * 0.75), far);
	return c;
}

// d: metres to the three sides of the triangle
vec3 roof(vec3 c, vec3 d, int style) {
	float slope = sqrt(max(1.0 - face.y * face.y, 1e-4));
	vec3 across = normalize(cross(face, vec3(0.0, 1.0, 0.0)) + vec3(1e-5, 0.0, 0.0));
	vec2 q = vec2(dot(at, across), at.y / slope);
	if (style == 2) q = at.xz;
	vec2 w = fwidth(q) * 0.75;
	vec3 dw = fwidth(d) * 0.75;
	float ww = max(dw.x, max(dw.y, dw.z));
	float side = min(d.x, min(d.y, d.z));
	if (style == 1) {
		float row = floor(q.y / 0.36);
		float fade = 1.0 - smoothstep(0.05, 0.13, max(w.x, w.y));
		c *= 1.0 - 0.16 * every(q.y, 0.36, 0.03, w.y);
		float luck = hash(vec2(floor(q.x / 0.42 + 0.5 * mod(row, 2.0)), row));
		c *= 1.0 + fade * (0.09 * step(0.84, luck) - 0.10 * step(luck, 0.12));
	} else if (style == 3) {
		c *= 1.0 - 0.16 * every(q.x, 0.6, 0.05, w.x);
	} else {
		c = mix(c * 1.14, c, smoothstep(0.32 - ww, 0.32 + ww, side));          // the raised rim
		c = mix(c, c * 0.72, line(side - 0.36, 0.04, ww));
	}
	vec3 wide = clamp(dw * 1.6, vec3(0.025), vec3(0.3));
	vec3 e = 1.0 - smoothstep(wide, wide * 1.6, d);
	return mix(c, INK, 0.85 * max(e.x, max(e.y, e.z)));
}

vec3 old_wall(vec3 c, vec2 uv, vec2 w) {
	vec2 wall = abs(size);
	float far = smoothstep(0.35, 1.1, max(w.x, w.y));
	float n = max(1.0, floor((wall.x - 0.6) / 2.7));
	float pitch = wall.x / n;
	float storeys = max(1.0, floor(wall.y / 3.0));
	vec2 cell = vec2(fract(uv.x / pitch) * pitch - pitch * 0.5, mod(uv.y, wall.y / storeys));
	if (uv.y > 0.0) {
		float frame = box(cell, vec2(-0.66, 0.85), vec2(0.66, 2.45), w);
		float pane = box(cell, vec2(-0.55, 0.96), vec2(0.55, 2.34), w) * (1.0 - box(cell, vec2(-0.035, 0.9), vec2(0.035, 2.4), w));
		float shine = box(cell + vec2(cell.y * 0.35, 0.0), vec2(0.15, 1.3), vec2(0.5, 2.2), w);
		vec3 f = mix(c, vec3(1.0), frame);
		f = mix(f, mix(vec3(0.20, 0.36, 0.62), vec3(0.45, 0.68, 0.92), shine), pane);
		f = mix(f, c * 0.72, box(cell, vec2(-0.75, 0.72), vec2(0.75, 0.85), w));
		c = mix(f, mix(c, vec3(0.36, 0.5, 0.72), 0.22), far);
	}
	return mix(c, c * 0.80, 1.0 - smoothstep(0.55 - w.y, 0.55 + w.y, uv.y));   // plinth
}

// One window that fills its wall, for dormers.
vec3 pane(vec3 c, vec2 uv, vec2 w) {
	float edge = size.x < 1.0 ? 0.09 : 0.2;             // a window in the slope of the roof has a thin frame
	float open = box(uv, vec2(edge, edge + 0.02), size - vec2(edge), w);
	vec3 g = glass(uv - vec2(size.x * 0.4, 0.2), w, 0.6);
	if (lamps > 0.0) {                                  // the same luck for the whole pane: that of its corner
		vec3 along = normalize(cross(face, vec3(0.0, 1.0, 0.0)));
		vec3 corner = at - along * uv.x - normalize(vec3(0.0, 1.0, 0.0) - face * face.y) * uv.y;
		g = lit_up(g, hash(floor(corner.xz * 4.0 + 0.5)), 0.3);
	}
	float bar = 0.0;
	if (size.x > 2.2) bar = max(line(uv.x - size.x * 0.5, 0.07, w.x), line(abs(uv.x - size.x * 0.5) - size.x * 0.25, 0.03, w.x));
	else if (size.x > 1.0) bar = max(line(uv.x - size.x * 0.5, 0.04, w.x), line(uv.y - size.y * 0.66, 0.04, w.y));
	g = mix(g, vec3(0.95), bar);
	return mix(mix(c, g, open), mix(c, GLASS, 0.45), smoothstep(0.2, 0.7, max(w.x, w.y)));
}

// Iron bars before a wall of the colour c.
vec3 rail(vec3 c, vec2 uv, vec2 w) {
	float bars = max(every(uv.x, 0.17, 0.02, w.x), max(line(size.y - uv.y - 0.05, 0.05, w.y), line(uv.y - 0.08, 0.03, w.y)));
	bars = max(bars, line(uv.y - size.y * 0.7, 0.02, w.y));
	bars = max(bars, 0.42 * smoothstep(0.03, 0.1, w.x));       // far away the bars are a shade
	return mix(c * 0.78, vec3(0.11, 0.12, 0.15), bars);
}

void vertex() {
	camera_offset = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - CAMERA_POSITION_WORLD.xz;
	size = UV2;
	vec4 four = floor(vec4(CUSTOM0.r, CUSTOM1.r, CUSTOM2.r, CUSTOM3.r) * 255.0 + 0.5);      // as Houses._skin packs them
	float tint = four.x + four.y * 256.0;
	skin = vec4(mod(tint, 32.0) / 31.0, mod(floor(tint / 32.0), 32.0) / 31.0, mod(floor(tint / 1024.0), 32.0) / 31.0, four.w);
	count = vec3(mod(four.z, 32.0), floor(four.z / 32.0), step(32768.0, tint));
	look = floor(COLOR.a * 255.0 + 0.5);
	bits = 0.0;
	info = vec4(0.0);
	if (look < 254.5) {
		bits = floor(look / 32.0);
		look = mod(look, 32.0);
	}
	if (look > 9.5 && look < 254.5) {     // unpack what Houses._pack put together
		size = vec2(mod(UV2.x, 16384.0) * 0.02, mod(UV2.y, 16384.0) * 0.01);
		vec2 rest = floor(UV2 / 16384.0);
		info = vec4((floor(rest.x / 32.0) + 0.5) / 32.0, mod(rest.y, 256.0) * 0.05, floor(rest.y / 256.0), mod(rest.x, 32.0) * 0.5);
	}
	face = NORMAL;
	at = VERTEX;
}
void fragment() {
	if (far_limit > 0.0 && length(camera_offset) >= far_limit) discard;
	vec3 c = COLOR.rgb;
	vec2 w = fwidth(UV) * 0.75;
	int style = int(look);
	if (style == 0 && bits > 1.5) c = mix(c, vec3(0.105, 0.19, 0.10), bare);      // Houses._flowers
	if (style == 7 || style == 8) {  // glazed roofs and greenhouse walls
		vec2 q = style == 7 ? mat2(vec2(0.84, -0.54), vec2(0.54, 0.84)) * at.xz : UV;
		vec2 fw = fwidth(q) * 0.75;
		float beam = max(every(q.x, 3.2, 0.10, fw.x), every(q.y, 3.0, 0.08, fw.y));
		float frame = max(every(q.x, 0.8, 0.035, fw.x), every(q.y, 1.5, 0.035, fw.y));
		c *= 0.91 + 0.09 * cos(q.x * 1.9635);
		c = mix(c, vec3(0.94), frame * 0.72);
		c = mix(c, vec3(0.22, 0.32, 0.38), beam);
	} else if (style == 9) {                             // parking decks: open bands between parapets, posts behind them
		float y = mod(UV.y, 2.9);
		float open = smoothstep(1.15 - w.y, 1.15 + w.y, y) * (1.0 - smoothstep(2.55 - w.y, 2.55 + w.y, y)) * step(UV.y, size.y - 1.0) * step(0.0, UV.y);
		vec3 deep = mix(vec3(0.16, 0.17, 0.22), vec3(0.34, 0.35, 0.40), smoothstep(1.6, 2.5, y));
		c = mix(c, mix(deep, c * 0.7, every(UV.x, 5.0, 0.2, w.x)), open * 0.92);
		c *= 1.0 - 0.12 * every(UV.y - 0.1, 2.9, 0.05, w.y);
	} else if (style > 0 && style < 4) {
		c = roof(c, vec3(UV, UV2.x), style);
	} else {
		vec2 wall = abs(size);
		if (style == 255) {
			if (size.x > 2.2) c = old_wall(c, UV, w);
		} else if (style >= 10) {
			c = facade(c, UV, w, style);
		} else if (style == 5) {
			c = pane(c, UV, w);
		} else if (style == 6) {
			c = rail(c, UV, w);
		} else if (style == 4) {
			c = mix(c, vec3(0.93, 0.91, 0.86), smoothstep(-0.5, 0.5, sin(UV.x * 10.5) / max(w.x * 10.5, 0.05)) * (1.0 - smoothstep(0.1, 0.3, w.x)));
		}
		if (wall.x > 0.0) {
			vec2 line_w = clamp(w * 1.6, vec2(0.03), vec2(0.35));
			if (style < 10) line_w = clamp(w * 1.3, vec2(0.012), vec2(0.1));
			float edge = 1.0 - smoothstep(line_w.x, line_w.x * 1.6, min(UV.x, wall.x - UV.x));
			if (style >= 10) edge *= smoothstep(0.5, 1.6, wall.x);      // slivers would be nothing but ink
			// a gable has its line on the roof
			float top = info.w > 0.0 ? 1.0 : abs(wall.y - UV.y);
			edge = max(edge, 1.0 - smoothstep(line_w.y, line_w.y * 1.6, top));
			if (style < 10) edge = max(edge, 1.0 - smoothstep(line_w.y, line_w.y * 1.6, UV.y));
			c = mix(c, INK, edge * 0.85);
		}
	}
	if (face.y > 0.35 && style != 7 && style != 8) {
		float clear = smoothstep(0.80, 0.84, hash(floor(at.xz * 0.35)) * 0.5 + 0.5 * hash(floor(at.xz * 0.8 + 5.0)));
		c = mix(c, vec3(0.90, 0.94, 1.0), snow * (1.0 - 0.55 * clear));
		c *= 1.0 - 0.22 * wet;
	}
	if (lamps > 0.0) {
		float glow = smoothstep(1.1, 1.9, c.r);
		EMISSION = mix(vec3(0.80, 0.62, 0.36), clamp(c - 2.0, 0.0, 1.0), step(2.15, c.r)) * glow;
		c = min(c, vec3(1.0)) * (1.0 - glow);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {       // street lamps and the bicycle's own: a warm pool with a soft edge in two steps
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float lit = smoothstep(0.065, 0.095, dot(NORMAL, LIGHT)) * smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(shade * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit);
	}
}

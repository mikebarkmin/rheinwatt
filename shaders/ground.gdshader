shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The ground: land painted from the map, paving, and the strips between them. Each material has a pattern of its own that fades into
// its mean colour before it gets finer than a pixel, so nothing shimmers. UV: city metres (paving: modulo 4096).
uniform int what = 0;              // 0 land with a picture, 1 paving, 2 strips beside the paving in the colour of the land, 3 imaginary land
uniform vec4 col : source_color = vec4(1.0);
uniform vec3 shade = vec3(0.50, 0.52, 0.80);
uniform float cut = 0.08;
uniform sampler2D ground : source_color, filter_linear, repeat_disable;
uniform sampler2D stuffs : filter_nearest, repeat_disable;      // red: kind + 8 * OsmLand.Stuff, green: direction of the pattern, half turns
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float autumn;       // see scripts/weather.gd
global uniform float snow;
global uniform float wet;
global uniform float frost;
global uniform float spring;
global uniform vec4 haze_paint : source_color;
const int LAWN = 0, MEADOW = 1, WOOD = 2, ASPHALT = 3, SLABS = 4, COBBLES = 5, GRAVEL = 6, SAND = 7, COURT = 8, PLATES = 9, FIELD = 10, GARDEN = 11, NONE = 12, BRICKS = 13, BAY = 14, WAVES = 15;
varying vec3 local;
varying vec2 spot;                 // the place in metres, near enough to zero to be exact
varying vec4 paint;
varying float firm;                // 1 on paving: its shade is that of the roads
varying vec2 ends;                  // paving: metres to the crossings at both ends of the piece, see Paving._lanes
varying vec2 lane;                 // paving: metres to the right of the middle of its street, and along it

float hash(vec2 p) { p = mod(p, 1024.0); return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
#include "waves.gdshaderinc"
// How much of a pixel (f metres wide) a joint of width w covers, one every `period` metres.
float seam(float x, float period, float w, float f) {
	float d = abs(fract(x / period + 0.5) - 0.5) * period;
	float line = clamp((w * 0.5 + f * 0.5 - d) / f, 0.0, min(1.0, w / f));
	return mix(line, w / period, smoothstep(0.20, 0.50, f / period));
}
// Stones in rows, every second row shifted by a half: x joints, y a number for each stone, 0.5 where they are too small to see.
vec2 bond(vec2 p, vec2 size, float w, vec2 f) {
	float row = floor(p.x / size.x);
	float y = p.y + mod(row, 2.0) * size.y * 0.5;
	float joint = max(seam(p.x, size.x, w, f.x), seam(y, size.y, w, f.y));
	float fine = max(f.x / size.x, f.y / size.y);
	return vec2(joint, mix(hash(vec2(row, floor(y / size.y)) + 3.0), 0.5, smoothstep(0.25, 0.7, fine)));
}
// The colour c with the pattern of its material. p: across and along, f: size of a pixel in both.
vec3 made(vec3 c, int stuff, vec2 p, vec2 f, float far) {
	if (stuff == SLABS) {
		vec2 s = bond(p, vec2(0.42, 0.42), 0.022, f);
		return c * (0.985 + 0.05 * (s.y - 0.5)) * (1.0 - 0.20 * s.x);
	}
	if (stuff == COBBLES) {
		vec2 s = bond(p, vec2(0.15, 0.19), 0.030, f);
		return c * (1.03 + 0.17 * (s.y - 0.5)) * (1.0 - 0.27 * s.x);
	}
	if (stuff == BRICKS) {
		vec2 s = bond(p, vec2(0.11, 0.22), 0.012, f);
		return c * (1.0 + 0.10 * (s.y - 0.5)) * (1.0 - 0.18 * s.x);
	}
	if (stuff == PLATES) {
		float s = max(seam(p.x, 5.0, 0.05, f.x), seam(p.y, 5.0, 0.05, f.y));
		return c * (1.0 + 0.03 * (hash(floor(p / 5.0)) - 0.5)) * (1.0 - 0.18 * s);
	}
	if (stuff == ASPHALT) {
		float near = 1.0 - smoothstep(5.0, 13.0, far);
		c *= 1.0 + 0.030 * (vn(p * vec2(0.5, 0.12)) - 0.5);
		if (near <= 0.0) return c;
		float grain = vn(p * 31.0);
		return c * (1.0 - near * (0.085 * smoothstep(0.80, 0.84, grain) - 0.05 * (1.0 - smoothstep(0.14, 0.18, grain))));
	}
	if (stuff == GRAVEL || stuff == SAND || stuff == COURT) {
		float near = 1.0 - smoothstep(5.0, 16.0, far);
		c *= 1.0 + 0.05 * (vn(p * 0.35) - 0.5);
		if (near <= 0.0 || stuff == COURT) return c;
		float grain = vn(p * 17.0 + 4.0);
		float much = stuff == GRAVEL ? 1.0 : 0.45;
		return c * (1.0 - near * much * (0.17 * smoothstep(0.76, 0.79, grain) - 0.10 * (1.0 - smoothstep(0.20, 0.23, grain))));
	}
	return c;
}
void vertex() {
	local = VERTEX;
	spot = what == 1 ? UV : VERTEX.xz + mod(floor(UV - VERTEX.xz + 0.5), 4096.0);
	if (what == 2) spot = mod(UV, 4096.0);
	paint = COLOR;
	lane = UV2;
	ends = CUSTOM0.xy + 100.0;
}
float is(vec3 a, vec3 b) { vec3 d = a - b; return 1.0 - smoothstep(0.0003, 0.0011, dot(d, d)); }

void fragment() {
	vec3 c = col.rgb;
	float far = -VERTEX.z;
	int stuff = LAWN;
	vec2 p = spot;                      // across and along
	float lake = 0.0;
	float edge = 100.0;                 // paving: metres to the kerb, below zero on the pavement
	float roadway = 0.0;
	float half_wide = 0.0;              // of the roadway or path
	float open = 1.0;                   // 0 on a crossing, where a way has no edges
	if (what == 0) {
		// brushed edges: wobble the lookup, then blend only across the borders of the pixels
		vec2 q = local.xz * 2.0 + (vec2(vn(spot * 1.7), vn(spot * 1.7 + 31.0)) - 0.5) * 0.9 - 0.5;
		vec2 w = clamp(fwidth(local.xz * 2.0), 0.16, 1.0);
		vec4 g = texture(ground, (floor(q) + clamp((fract(q) - 0.5) / w + 0.5, 0.0, 1.0) + 0.5) / 192.0);
		vec2 m = texelFetch(stuffs, ivec2(clamp(floor(q + 0.5), 0.0, 191.0)), 0).rg;
		int code = int(m.r * 255.0 + 0.5);
		stuff = code / 8;
		int kind = code % 8;                // as OsmLand.Kind: the alpha alone also passes these numbers where two areas blend
		vec3 told = g.rgb / max(g.a, 0.01);
		float turn = m.g * 255.0 / 254.0 * 3.14159265;
		vec2 dir = vec2(cos(turn), sin(turn));
		p = vec2(dot(spot, vec2(-dir.y, dir.x)), dot(spot, dir));
		if (stuff == BAY) {
			float d = dot(UV, dir);
			float stripe = abs(mod(d + 1.3, 2.6) - 1.3);
			float blur = max(0.01, fwidth(d) * 0.5);
			float ink = (1.0 - smoothstep(0.07 - blur, 0.07 + blur, stripe)) * min(1.0, 0.1 / blur);
			told = mix(told, vec3(0.86), ink);
			stuff = ASPHALT;
		} else if (kind == 5 && g.a > 0.955 && g.a < 0.985) {      // a field: drilled rows close by, the tracks of the tractor further off
			float way = (floor(g.a * 255.0 + 0.5) - 244.0) * 0.4488;      // the direction of its longest edge, see OsmLand
			float across = dot(UV, vec2(cos(way), sin(way)));
			across += (vn(UV * 0.08) - 0.5) * 1.5;
			float fine = fwidth(across);
			told *= 1.0 - 0.16 * smoothstep(0.50, 0.56, fract(across / 0.62)) * (1.0 - smoothstep(0.10, 0.28, fine));
			float track = abs(abs(fract(across / 21.0) - 0.5) * 21.0 - 0.95);
			told *= 1.0 - 0.24 * (1.0 - smoothstep(0.20, 0.26, track)) * (1.0 - smoothstep(0.3, 1.2, fine));
			told *= 1.0 + 0.06 * (vn(UV * 0.035) - 0.5);
		}
		if (kind == 5 && g.a > 0.923 && g.a < 0.951) {      // fleece over young vegetables: long sheets with soil between them
			float way = (floor(g.a * 255.0 + 0.5) - 236.0) * 0.4488;
			float across = dot(UV, vec2(cos(way), sin(way)));
			float fine = clamp(fwidth(across) / 2.6, 0.0, 1.0);
			float gap = mix(smoothstep(0.80, 0.82, fract(across / 2.6)), 0.2, smoothstep(0.1, 0.5, fine));
			told *= 1.0 - 0.07 * smoothstep(0.50, 0.53, vn(vec2(across * 0.9, dot(UV, vec2(-sin(way), cos(way))) * 0.25)));
			told = mix(told, vec3(0.60, 0.48, 0.35), gap);
		}
		float sheet = (kind == 3 ? 1.0 : 0.0) * smoothstep(0.68, 0.74, g.a) * (1.0 - smoothstep(0.84, 0.90, g.a));
		if (sheet > 0.0) {       // water: drifting patches and hard white glints
			vec2 flow = UV * vec2(0.10, 0.16) + TIME * vec2(0.05, 0.03);
			float swell = vn(flow * 1.3) * 0.6 + vn(flow * 4.0 - TIME * 0.12) * 0.4;
			vec3 sea = mix(vec3(0.075, 0.32, 0.60), vec3(0.12, 0.45, 0.72), smoothstep(0.47, 0.50, swell));
			float glint = smoothstep(0.70, 0.73, vn(vec2(UV.x * 0.5, UV.y * 1.6) + TIME * vec2(0.25, 0.1)) * 0.7 + vn(UV * 1.9 - TIME * 0.2) * 0.3);
			told = mix(told, sea + vec3(0.45) * glint, sheet);
			lake = sheet * smoothstep(0.4, 0.6, g.a);
		}
		float known = smoothstep(0.4, 0.6, g.a);
		if (known < 0.5) stuff = LAWN;
		c = mix(c, told, known);
	} else if (what == 1) {
		c = paint.rgb;
		p = dot(lane, lane) > 0.0 ? lane : spot;      // the imaginary road has no lanes
		if (paint.a < 0.99) {
			half_wide = paint.a * 12.8;
			open = smoothstep(0.0, 1.2, min(ends.x, ends.y));
			edge = half_wide - abs(lane.x);
			if (edge > 0.0) edge = mix(max(edge, 1.5), edge, open);
			roadway = step(1.9, paint.a * 12.8);
		}
	} else if (what == 2) {
		c = paint.rgb;
		stuff = c.g > c.b * 1.25 && c.g > c.r * 0.9 ? GARDEN : NONE;
	}
	vec2 f = max(fwidth(p), vec2(0.0005));
	vec3 lean = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float steep = 1.0 - smoothstep(0.92, 0.95, lean.y);
	bool green = stuff == LAWN || stuff == MEADOW || stuff == WOOD || stuff == GARDEN;
	bool hard = what == 1 || stuff >= ASPHALT && stuff <= PLATES || stuff == BRICKS || stuff == NONE || stuff == WAVES;
	float close = 1.0 - smoothstep(12.0, 30.0, far);
	float line = 0.0;                   // white paint on the road
	if (what == 1) {
		float a = is(c, vec3(0.498, 0.525, 0.651)) + is(c, vec3(0.631, 0.624, 0.682));
		float s = is(c, vec3(0.749, 0.749, 0.792)) + is(c, vec3(0.788, 0.765, 0.722));
		float k = is(c, vec3(0.702, 0.678, 0.690));
		float r = is(c, vec3(0.796, 0.706, 0.529)) + is(c, vec3(0.741, 0.710, 0.643));
		float b = is(c, vec3(0.710, 0.439, 0.373));
		float red = is(c, vec3(0.788, 0.518, 0.455));
		line = step(0.93, min(c.r, min(c.g, c.b)));
		vec3 raw = c;
		if (a > 0.0) {
			c = mix(c, made(raw, ASPHALT, p, f, far), min(a, 1.0));
			if (edge < 50.0 && roadway > 0.5) {
				c *= 1.0 - 0.030 * a * smoothstep(0.55, 0.15, abs(abs(lane.x) - 1.5));      // where the wheels run
				float piece = floor(lane.y / 23.0);                    // a repaired place now and then
				float luck = hash(vec2(piece, 5.0));
				vec2 at = vec2(lane.x - (luck * 40.0 - floor(luck * 40.0) - 0.5) * 3.0, fract(lane.y / 23.0) * 23.0 - 11.0);
				vec2 rim = vec2(0.55 + luck * 0.5, 1.0 + 4.0 * hash(vec2(piece, 9.0))) - abs(at);
				float inside = min(rim.x, rim.y);
				float fz = max(f.x, f.y);
				float on = step(0.72, luck) * a * (1.0 - smoothstep(30.0, 60.0, far));
				c *= 1.0 - on * (0.045 * smoothstep(-fz, fz, inside) + 0.16 * smoothstep(0.03 + fz, 0.0, abs(inside)) * min(1.0, 0.05 / fz));
			}
		}
		if (s > 0.0) c = mix(c, made(raw, SLABS, p, f, far), min(s, 1.0));
		if (k > 0.0) c = mix(c, made(raw, COBBLES, p, f, far), k);
		if (b > 0.0) c = mix(c, made(raw, BRICKS, p, f, far), b);
		float wave = is(raw, vec3(0.659, 0.710, 0.722));      // Paving.WAVES
		if (wave > 0.0) c = mix(c, waves(spot), wave);
		if (red > 0.0) c = mix(c, made(raw, BRICKS, p, f, far), red * 0.7);
		if (r > 0.0) {
			vec3 loose = made(raw, GRAVEL, p, f, far);
			if (edge < 50.0) {              // two beaten tracks with a green ridge between them on lanes in the fields, one on a path
				float ragged = (vn(lane * vec2(3.0, 0.8)) - 0.5) * 0.5;
				if (half_wide > 1.2) loose = mix(loose, vec3(0.42, 0.60, 0.26), 0.85 * open * smoothstep(0.32, 0.24, abs(lane.x) + ragged * 0.6) * is(raw, vec3(0.796, 0.706, 0.529)));
				loose *= 1.0 + 0.05 * open * smoothstep(0.35, 0.1, abs(abs(lane.x) - (half_wide > 1.2 ? 0.75 : 0.0)));
				loose = mix(loose, vec3(0.50, 0.62, 0.30), 0.55 * smoothstep(0.20, 0.05, edge + ragged) * step(0.0, edge));
			}
			c = mix(c, loose, min(r, 1.0));
		}
	} else if (what == 0 && hard && steep > 0.0 && max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)) < 0.16) {
		// paved ground that falls away is held by a wall: courses of big stones, the joints level
		vec3 flat_c = stuff == WAVES ? waves(spot) : made(c, stuff, p, f, far);
		vec2 q = vec2(local.y, abs(lean.x) > abs(lean.z) ? spot.y : spot.x);
		vec2 s = bond(q, vec2(0.55, 1.5), 0.045, max(fwidth(q), vec2(0.0005)));
		c = mix(flat_c, mix(c, vec3(0.70, 0.67, 0.62), 0.75) * (1.0 + 0.07 * (s.y - 0.5)) * (1.0 - 0.20 * s.x), steep);
	} else if (stuff == WAVES) c = waves(spot);
	else if (hard) c = made(c, stuff, p, f, far);
	else if (what == 3) {
		float n = vn(UV * 0.16) * 0.65 + vn(UV * 0.7) * 0.25 + vn(UV * 3.0) * 0.10;
		c = mix(c, c * vec3(0.72, 0.89, 0.68), smoothstep(0.50, 0.515, n));
		c = mix(c, c * vec3(1.28, 1.12, 0.9), 1.0 - smoothstep(0.33, 0.345, n));
	} else if (green) {
		float broad = vn(spot * 0.055) * 0.65 + vn(spot * 0.19 + 7.0) * 0.35 - 0.5;
		if (stuff == WOOD) {
			c *= 1.0 + 0.16 * broad;
			float litter = vn(spot * 11.0);
			c = mix(c, vec3(0.40, 0.29, 0.15), 0.30 * close * smoothstep(0.66, 0.69, litter));
			c = mix(c, vec3(0.33, 0.43, 0.18), 0.28 * close * (1.0 - smoothstep(0.27, 0.30, litter)));
		} else if (stuff == MEADOW) {
			c = mix(c, c * vec3(1.30, 1.04, 0.80), smoothstep(-0.15, 0.30, broad) * 0.55);
			float gust = vn(spot * vec2(0.055, 0.10) - TIME * vec2(0.22, 0.10));      // the wind runs over the tall grass
			c *= 1.0 + 0.10 * smoothstep(0.55, 0.75, gust);
			float stalks = vn(spot * vec2(7.0, 2.2));
			c *= 1.0 - close * (0.075 * smoothstep(0.62, 0.66, stalks) - 0.05 * (1.0 - smoothstep(0.24, 0.28, stalks)));
		} else {
			c *= 1.0 + 0.10 * broad;
			float dabs = vn(spot * vec2(8.0, 3.2));
			c *= 1.0 - close * (0.065 * smoothstep(0.70, 0.73, dabs) - 0.04 * (1.0 - smoothstep(0.20, 0.23, dabs)));
			vec2 cell = floor(spot * 2.2);                         // daisies
			float bloom = step(0.93, hash(cell)) * step(0.52, vn(spot * 0.13 + 20.0)) * step(0.5, 1.0 - max(autumn, max(snow, frost)));
			c = mix(c, vec3(0.95), bloom * close * smoothstep(0.10, 0.06, length(fract(spot * 2.2) - 0.5 - (vec2(hash(cell + 5.0), hash(cell + 9.0)) - 0.5) * 0.7)) * (0.5 + 0.5 * spring));
		}
		c = mix(c, c * vec3(0.90, 1.10, 0.75), spring * 0.35);
	}
	float flat_on = step(0.9, lean.y);
	if (autumn > 0.0) {
		if (!hard) c = mix(c, c * vec3(1.30, 0.98, 0.74), autumn * 0.5 * (1.0 - lake));
		// fallen leaves: drifts on grass, a seam along the kerb, a few everywhere
		float much = 0.0;
		float drift = vn(spot * 0.21 + 5.0);
		if (green) much = stuff == WOOD ? 0.45 : 0.34 * smoothstep(0.42, 0.70, drift);
		else if (what == 1) {
			much = 0.05 + 0.10 * smoothstep(0.55, 0.75, drift);
			if (edge < 50.0) much += (roadway > 0.5 ? 0.62 * smoothstep(0.75, 0.05, edge) * step(-0.02, edge) : 0.0) * smoothstep(0.30, 0.55, vn(vec2(lane.y * 0.35, 3.0))) + 0.16 * step(edge, 0.0);
		} else if (stuff != FIELD && lake < 0.5) much = 0.05 + 0.12 * smoothstep(0.50, 0.70, drift);
		vec2 q = spot * 6.5;
		vec2 cell = floor(q);
		float pick = hash(cell + 2.0);
		vec2 o = fract(q) - 0.5 - (vec2(hash(cell + 7.0), hash(cell + 13.0)) - 0.5) * 0.45;
		float turn = pick * 60.0;
		o = vec2(o.x * cos(turn) - o.y * sin(turn), o.x * sin(turn) + o.y * cos(turn));
		vec3 tone = fract(pick * 17.0) < 0.45 ? vec3(0.84, 0.54, 0.12) : fract(pick * 17.0) < 0.75 ? vec3(0.76, 0.36, 0.10) : vec3(0.56, 0.24, 0.12);
		float one = step(pick, much) * (1.0 - smoothstep(0.30, 0.34, abs(o.x) * 0.8 + abs(o.y) * 1.7));
		float blur = smoothstep(9.0, 22.0, far);
		c = mix(c, mix(tone, vec3(0.74, 0.42, 0.13), blur), autumn * mix(one, much * 0.42, blur) * flat_on * (1.0 - lake));
	}
	if (wet > 0.0) {
		c *= 1.0 - (hard ? 0.28 : 0.16) * wet * (1.0 - lake);
		if (hard && what != 2 && flat_on > 0.5) {
			float low = vn(what == 1 ? vec2(lane.x * 0.8, lane.y * 0.22) + 11.0 : spot * 0.30 + 11.0) * 0.72 + vn(spot * 1.3) * 0.28;
			if (edge < 50.0 && roadway > 0.5) low += 0.12 * smoothstep(1.1, 0.2, edge) - 0.07;      // water stands by the kerb
			if (edge < 0.0 || roadway < 0.5) low -= 0.04;
			float fz = fwidth(low);
			float pool = smoothstep(0.66 - fz, 0.67 + fz, low) * wet;
			c = mix(c, mix(vec3(0.20, 0.24, 0.34), haze_paint.rgb, 0.50), pool * 0.72);
			if (far < 20.0) {                                    // rings of the drops
				vec2 q = spot * 1.7;
				vec2 cell = floor(q);
				float beat = fract(TIME * 0.9 + hash(cell));
				float ring = abs(length(fract(q) - 0.5 - (vec2(hash(cell + 7.0), hash(cell + 13.0)) - 0.5) * 0.4) - beat * 0.3);
				c += vec3(0.25) * (1.0 - smoothstep(0.012, 0.03, ring)) * (1.0 - beat) * (1.0 - smoothstep(8.0, 20.0, far)) * wet * sun_light;
			}
		}
	}
	if (frost > 0.0) {
		float rime = vn(spot * 0.4) * 0.5 + vn(spot * 5.0) * 0.5;
		c = mix(c, c * vec3(1.05, 0.92, 0.80), hard ? 0.0 : 0.5 * frost * (1.0 - lake));      // grass is dull in winter
		c = mix(c, vec3(0.82, 0.88, 0.92), frost * (1.0 - lake) * (hard ? 0.05 : 0.26 + 0.24 * smoothstep(0.35, 0.65, rime)));
	}
	if (snow > 0.0) {
		vec3 white = vec3(0.90, 0.94, 1.0) * (1.0 - 0.05 * vn(spot * 0.11) - 0.025 * vn(spot * 0.6));
		float cover = 0.97;
		if (what == 1) {
			float ragged = (vn(vec2(lane.y * 0.9, floor(lane.x * 0.5))) - 0.5) * 0.45 + (vn(lane * 5.0) - 0.5) * 0.16;
			float fz = max(fwidth(lane.x), 0.03);
			if (edge > 50.0) cover = is(paint.rgb, vec3(0.498, 0.525, 0.651)) > 0.5 ? 0.10 : 0.80;
			else if (roadway > 0.5 && edge > 0.0) {        // cleared, with a bank along the kerb and a ridge between the tracks
				float by_kerb = smoothstep(0.55 + fz, 0.55 - fz, edge + ragged);
				float ridge = smoothstep(0.20 + fz, 0.20 - fz, abs(lane.x) + ragged * 0.9) * smoothstep(0.35, 0.6, vn(vec2(lane.y * 0.07, 1.0))) * open;
				cover = max(0.10, max(by_kerb * 0.95, ridge * 0.75));
			} else if (edge > 0.0) {                      // a path: trodden in the middle
				cover = mix(0.95, 0.30, smoothstep(0.10 - fz, 0.10 + fz, 3.0 * (1.0 - open) + half_wide * 0.62 - abs(lane.x) + ragged * 0.5));
			} else cover = 0.80 - 0.22 * smoothstep(0.35, 0.65, vn(lane * vec2(1.2, 0.25)));      // pavements: a thin, trodden cover
		} else if (hard) cover = 0.90;
		else if (stuff != FIELD) {                          // blades and stalks stick out
			float tips = vn(spot * vec2(9.0, 4.0) + 3.0);
			cover -= (stuff == MEADOW ? 0.34 : 0.16) * close * smoothstep(0.78, 0.82, tips + (1.0 - snow) * 0.16);
		} else cover = 0.88;
		c = mix(c, white, smoothstep(0.0, 0.7, snow) * cover * (1.0 - lake) * (1.0 - 0.6 * line));
	}
	firm = hard ? 1.0 : 0.0;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
void light() {                       // as in cel.gdshader
	if (!LIGHT_IS_DIRECTIONAL) {
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float lit = smoothstep(cut - 0.015, cut + 0.015, dot(NORMAL, LIGHT)) * smoothstep(0.42, 0.58, ATTENUATION);
		DIFFUSE_LIGHT += mix(mix(shade, vec3(0.50, 0.52, 0.80), firm) * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, lit);
	}
}

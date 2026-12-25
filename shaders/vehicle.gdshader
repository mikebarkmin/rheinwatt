shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Cars, trams, buses and ships, see scripts/vehicles.gd for what UV.x says. UV.y: millimetres that a thin patch lies above the skin. UV2: hub of a wheel that turns (height, z).
// In a MultiMesh the paint is in the custom data of each one, otherwise in `paint`.
uniform vec3 paint = vec3(0.0);
uniform float roll = 0.0;       // turn of the wheels
uniform float lit = 0.0;        // 1: on the road, lamps on
uniform float brake = 0.0;
uniform float blink = 0.0;      // -1 right, 1 left
uniform float inside = 0.0;     // 1: light behind the panes after dark
uniform float seat = 1.8;       // height of the shoulders of those who sit inside
uniform float luck = 0.0;       // who sits where
global uniform vec3 sun_light;
global uniform vec3 sun_dim;
global uniform float lamps;
global uniform float snow;
global uniform float wet;
global uniform vec4 haze_paint : source_color;
varying vec3 local;
varying vec3 eye;
varying flat vec3 coat;
varying vec3 side;
varying flat int stuff;
varying flat float dyed;        // 1: a boat with a coloured hull

float hash(vec2 p) { p = mod(p, 1024.0); return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 linear(vec3 c) { return pow(c, vec3(1.55)); }      // a little lighter than true, like the rest of the city
void vertex() {
	stuff = int(UV.x + 0.5);
	coat = linear(INSTANCE_CUSTOM.rgb + paint);
	dyed = step(0.25, fract(INSTANCE_CUSTOM.a));
	if (UV2.x != 0.0 && roll != 0.0) {
		vec2 q = VERTEX.yz - UV2;
		vec2 t = vec2(cos(roll), sin(roll));
		VERTEX.yz = UV2 + vec2(q.x * t.x - q.y * t.y, q.x * t.y + q.y * t.x);
		NORMAL.yz = vec2(NORMAL.y * t.x - NORMAL.z * t.y, NORMAL.y * t.y + NORMAL.z * t.x);
	}
	local = VERTEX;
	side = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	if (UV.y > 0.5) {      // a patch lies a hair in front of what it is laid on, further away as well
		vec4 near = PROJECTION_MATRIX * (v * vec4(vec3(1.0 - 0.00005 * UV.y), 1.0));
		c.z = near.z / near.w * c.w;
	}
	if (IN_SHADOW_PASS && UV.y > 0.5) c = vec4(2.0, 2.0, 2.0, 1.0);      // the skin below throws the shadow, a patch would only spot itself
	POSITION = c;
}
void fragment() {
	vec3 c = linear(COLOR.rgb);
	vec3 glow = vec3(0.0);
	float dark = smoothstep(0.1, 0.6, lamps);
	bool clean = false;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	if (stuff >= 14) c *= dyed == (stuff == 14 ? 1.0 : 0.0) ? coat : vec3(1.0);
	if (stuff == 0) {          // three tones on the paint: what leans over the road, the sides, what looks at the sky
		c *= coat;
		c *= 0.80 + 0.13 * smoothstep(-0.03, 0.0, up) + 0.07 * smoothstep(0.30, 0.33, up);
		c = mix(c, haze_paint.rgb, 0.12 * smoothstep(0.80, 0.83, up));
	}
	else if (stuff == 1 || stuff >= 14) c = mix(c, haze_paint.rgb, 0.12 * smoothstep(0.80, 0.83, up));
	else if (stuff == 2 || stuff == 6 || stuff == 13) {      // glass: two slanting bands of sky that glide along as one passes
		vec3 to = normalize(eye - local);
		float s = local.z * 0.55 + local.y * 0.75 + local.x * 0.35 + to.z * 0.9;
		float f = fract(s * 0.8);
		float w = clamp(fwidth(s) * 0.8, 0.004, 0.3);
		float band = smoothstep(0.30 - w, 0.30 + w, f) * (1.0 - smoothstep(0.46 - w, 0.46 + w, f)) + smoothstep(0.51 - w, 0.51 + w, f) * (1.0 - smoothstep(0.55 - w, 0.55 + w, f));
		float on = stuff == 6 ? inside * dark : 0.0;
		c = mix(c, haze_paint.rgb * 0.75, band * 0.42 * (1.0 - 0.8 * on));
		if (stuff == 6) {        // heads and shoulders behind the windows of trams and buses
			bool across = abs(side.x) < 0.7;      // in front only the driver
			vec2 q = vec2(across ? local.x + 0.41 : local.z, local.y - seat);
			float seatn = floor(q.x / 0.82);
			float who = hash(vec2(seatn * 3.1 + sign(local.x) * 17.0, floor(luck * 50.0)));
			q.x = (fract(q.x / 0.82) - 0.5) * 0.82 + (across ? 0.0 : (who - 0.5) * 0.3);
			float gone = across ? max(step(0.5, abs(seatn)), step(side.z, 0.0)) : step(0.42, who);
			float body = min(length(q - vec2(0.0, 0.10)) - 0.115, max(length((q + vec2(0.0, 0.34)) * vec2(1.0, 0.75)) - 0.235, q.y));
			float seen = (1.0 - smoothstep(-0.008, 0.008, body)) * (1.0 - gone);
			c = mix(c, c * 0.45, seen * (1.0 - band));
			glow = vec3(0.92, 0.80, 0.55) * on * (1.0 - 0.80 * seen) * (0.86 + 0.14 * smoothstep(0.02, 0.05, local.y - seat - 0.42));
		}
		if (stuff == 13) {       // cabins of a ship: some have their lamp on
			vec2 room = floor(vec2(local.z / 3.3, local.y / 2.65) + 0.01);
			float home = step(0.52, hash(room + vec2(sign(local.x) * 7.0, floor(luck * 40.0))));
			glow = mix(vec3(0.95, 0.74, 0.42), vec3(0.85, 0.80, 0.66), hash(room * 1.7)) * home * inside * dark;
		}
		clean = true;
	}
	else if (stuff == 3) glow = vec3(1.0, 0.95, 0.80) * lit * (0.35 + 0.9 * dark);
	else if (stuff == 4) glow = vec3(1.0, 0.05, 0.05) * (lit * dark * 0.55 + brake * 0.9);
	else if (stuff == 5) glow = vec3(1.0, 0.12, 0.10) * brake * 1.1;
	else if (stuff == 7) { glow = c * (0.35 + 0.65 * dark); clean = true; }
	else if (stuff == 9) glow = vec3(1.0, 0.10, 0.08) * dark * 1.2;
	else if (stuff == 10) glow = vec3(0.05, 1.0, 0.35) * dark * 1.2;
	else if (stuff == 11) glow = vec3(1.0, 0.95, 0.85) * dark * 1.2;
	else if (stuff == 12) glow = vec3(1.0, 0.55, 0.05) * step(0.0, local.x * blink) * abs(blink) * step(0.5, fract(TIME * 1.4));
	if (snow > 0.0 && !clean) {
		c = mix(c, vec3(0.92, 0.95, 1.0), snow * smoothstep(0.42, 0.50, up + (vn(local.xz * 2.0) - 0.5) * 0.4) * (UV.y > 0.5 ? 0.0 : 1.0));
	}
	ALBEDO = c;
	EMISSION = glow;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {       // as in cel.gdshader
		float a = ATTENUATION * max(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.25 * (smoothstep(0.10, 0.16, a) + 1.1 * smoothstep(0.30, 0.38, a) + 0.4 * a);
	} else {
		float nl = dot(NORMAL, LIGHT);
		float shadow = smoothstep(0.42, 0.58, ATTENUATION);
		float day = smoothstep(0.065, 0.095, nl) * shadow;
		float shine = (stuff == 0 ? 0.35 : 0.0) * smoothstep(0.980, 0.986, dot(NORMAL, normalize(LIGHT + VIEW))) * day;
		DIFFUSE_LIGHT += mix(vec3(0.50, 0.52, 0.80) * sun_dim, vec3(1.0, 0.985, 0.94) * sun_light, day);
		SPECULAR_LIGHT += vec3(shine) * sun_light;
	}
}

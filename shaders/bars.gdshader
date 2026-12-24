shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
global uniform vec3 sun_light;
// The bars of a railing on one flat strip. UV.x runs along it in metres. Far away, where single bars would flicker, it is a haze.
uniform float every = 0.14;
void fragment() {
	float x = UV.x / every;
	float fine = fwidth(x);
	float edge = max(fine, 0.02);
	float bar = 1.0 - smoothstep(0.17 - edge * 0.5, 0.17 + edge * 0.5, abs(fract(x) - 0.5));
	ALBEDO = COLOR.rgb * sun_light;
	ALPHA = mix(bar, 0.42, smoothstep(0.35, 0.9, fine));
}

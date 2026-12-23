shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Distant ridge that fades into the haze towards its foot (UV.y = 0).
uniform vec4 col : source_color = vec4(1.0);
void fragment() { ALBEDO = mix(vec3(0.50, 0.82, 0.95), col.rgb, smoothstep(0.05, 0.9, UV.y)); }

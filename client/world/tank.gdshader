shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Water behind glass: a cool tint, brighter at the rim, and light playing on it.
float wave(vec2 p, float t) {
	return sin(p.x * 21.0 + t * 1.1 + 2.0 * sin(p.y * 13.0 - t * 0.7)) * sin(p.y * 17.0 - t * 0.9 + 1.5 * sin(p.x * 9.0 + t * 0.5));
}
varying vec3 spot;
void vertex() { spot = VERTEX; }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float play = smoothstep(0.55, 1.0, wave(spot.xy + spot.z, TIME)) * smoothstep(-0.25, 0.25, spot.y);
	ALBEDO = mix(vec3(0.20, 0.52, 0.55), vec3(0.75, 0.95, 0.95), rim * 0.7 + play * 0.35);
	EMISSION = vec3(0.05, 0.12, 0.13) + vec3(0.12) * play;
	ALPHA = 0.16 + 0.30 * rim + 0.08 * play;
	ROUGHNESS = 0.06;
}

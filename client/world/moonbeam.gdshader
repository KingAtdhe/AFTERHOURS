shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// A shaft of moonlight: strongest where one looks through the middle of it, with dust in it.
uniform vec3 tint : source_color = vec3(0.70, 0.86, 1.0);
varying float high;
varying vec3 pos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { high = UV.y; pos = VERTEX; }
void fragment() {
	float middle = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.4);
	float dust = 0.7 + 0.6 * noise(vec2(atan(pos.x, pos.z) * 3.0 + TIME * 0.05, pos.y * 0.7 - TIME * 0.08));
	ALBEDO = tint * middle * dust * 0.20 * smoothstep(1.0, 0.75, high) * (0.45 + 0.55 * high);
}

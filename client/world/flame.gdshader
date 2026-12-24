shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
varying float shift;
void vertex() { shift = MODEL_MATRIX[0].x * 7.0 + MODEL_MATRIX[3].x; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float t = mod(TIME, 600.0);
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float n = noise(vec2(x * 2.6 + shift, y * 2.4 - t * 2.3)) * 0.65 + noise(vec2(x * 6.0 - shift, y * 5.0 - t * 4.1)) * 0.35;
	x += (n - 0.5) * 0.75 * y;
	float body = 1.0 - smoothstep(0.0, 0.62 * (1.0 - y * 0.72), abs(x));
	float a = body * smoothstep(0.02, 0.12, y) * smoothstep(1.0, 0.28, y + (0.5 - n) * 0.9);
	ALBEDO = mix(vec3(1.0, 0.20, 0.03), vec3(1.0, 0.66, 0.22), a * (1.0 - y * 0.6)) * a * 0.62;
}

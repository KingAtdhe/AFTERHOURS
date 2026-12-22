shader_type spatial;
render_mode unshaded, shadows_disabled;
// Pool surface: tiled floor seen through moving water, underwater light at night.
uniform float lit = 0.0;
uniform vec3 sky : source_color = vec3(0.6, 0.8, 0.9);
varying vec3 pos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
vec2 cell(vec2 p) { return vec2(hash(p), hash(p + 17.3)); }
float web(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float a = 8.0, b = 8.0;
	for (int x = -1; x < 2; x++) for (int y = -1; y < 2; y++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = g + 0.5 + 0.38 * sin(mod(TIME, 1000.0) * 0.8 + 6.28 * cell(i + g)) - f;
		float d = dot(o, o);
		if (d < a) { b = a; a = d; } else if (d < b) b = d;
	}
	return sqrt(b) - sqrt(a);
}
void vertex() { pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = normalize(pos - CAMERA_POSITION_WORLD);
	float t = mod(TIME, 1000.0);
	vec2 wave = vec2(sin(pos.x * 3.1 + t * 1.3 + sin(pos.z * 1.7 + t)), cos(pos.z * 3.7 - t * 1.1 + sin(pos.x * 2.1)));
	vec2 floor_ = pos.xz + d.xz / max(-d.y, 0.25) * 1.05 + wave * 0.05;
	vec2 grid = smoothstep(0.03, 0.06, abs(fract(floor_ / 0.32) - 0.5) - 0.44);
	float tile = 1.0 - 0.28 * max(grid.x, grid.y) + 0.10 * (hash(floor(floor_ / 0.32 + 0.5)) - 0.5);
	float caustic = pow(1.0 - clamp(web(floor_ * 1.7) * 1.9, 0.0, 1.0), 6.0);
	vec3 water = mix(vec3(0.05, 0.42, 0.50), vec3(0.03, 0.50, 0.58), lit) * tile;
	water *= mix(1.0, 0.72 + 0.35 * sin(pos.x * 0.9) * sin(pos.x * 0.9), lit);
	water += vec3(0.35, 0.62, 0.58) * caustic * mix(0.50, 0.26, lit);
	float fresnel = pow(1.0 - abs(d.y), 4.0);
	ALBEDO = mix(water, sky, clamp(fresnel * 0.8 + 0.04 * wave.x, 0.0, 0.85));
}

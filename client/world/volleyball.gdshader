shader_type spatial;
varying vec3 local;
void vertex() { local = normalize(VERTEX); }
void fragment() {
	vec3 a = abs(local);
	float m = max(a.x, max(a.y, a.z));
	float s = m == a.x ? local.y : (m == a.y ? local.z : local.x);
	float band = s / m * 1.5;
	float seam = min(abs(fract(band + 0.5) - 0.5), 1.0);
	seam = min(abs(band - 0.5), abs(band + 0.5));
	float face = min(m - a.x + step(m, a.x) * 9.0, min(m - a.y + step(m, a.y) * 9.0, m - a.z + step(m, a.z) * 9.0));
	vec3 col = abs(band) < 0.5 ? vec3(0.95, 0.88, 0.72) : vec3(0.05, 0.36, 0.42);
	ALBEDO = col * (0.55 + 0.45 * smoothstep(0.0, 0.05, min(seam, face)));
	ROUGHNESS = 0.6;
}

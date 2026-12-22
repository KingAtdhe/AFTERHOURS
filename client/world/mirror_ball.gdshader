shader_type spatial;
render_mode unshaded;
// Facets that catch the coloured lights as the ball turns.
varying vec3 local;
void vertex() { local = normalize(VERTEX); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
void fragment() {
	float turn = mod(TIME, 600.0) * 0.35;
	vec2 uv = vec2((atan(local.x, local.z) / 6.2832 + 0.5), acos(local.y) / 3.1416) * vec2(34.0, 17.0);
	vec2 cell = floor(uv + vec2(turn * 5.4, 0.0));
	vec2 f = fract(uv + vec2(turn * 5.4, 0.0));
	float seam = step(0.07, f.x) * step(0.07, f.y);
	float glint = pow(hash(cell + floor(turn * 9.0)), 9.0);
	vec3 base = mix(vec3(0.05, 0.05, 0.08), vec3(0.42, 0.40, 0.52), hash(cell));
	vec3 lamp = 0.5 + 0.5 * cos(6.2832 * (hash(cell.yx) + vec3(0.0, 0.33, 0.67)));
	ALBEDO = (base * (0.55 + 0.45 * local.y) + (lamp * 0.5 + 0.6) * glint) * seam;
}

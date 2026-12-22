shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled;
// Pools ripple outward; the falling sheet is broken into moving strands.
uniform float falling = 0.0;
varying vec3 local;
void vertex() { local = VERTEX; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float t = mod(TIME, 600.0);
	if (falling > 0.5) {
		float a = floor(atan(local.x, local.z) * 14.0);
		float strand = noise(vec2(a * 3.7, local.y * 2.2 + t * 4.5));
		ALBEDO = vec3(0.80, 0.90, 0.94);
		ALPHA = smoothstep(0.45, 0.85, strand) * 0.5;
		ROUGHNESS = 0.25;
	} else {
		float r = length(local.xz);
		float wave = sin(r * 26.0 - t * 5.0) * 0.5 + noise(local.xz * 7.0 + t * 0.7) - 0.5;
		ALBEDO = mix(vec3(0.10, 0.34, 0.38), vec3(0.42, 0.66, 0.68), clamp(0.35 + wave * 0.35, 0.0, 1.0));
		ALPHA = 0.82;
		ROUGHNESS = 0.08;
		SPECULAR = 0.6;
	}
}

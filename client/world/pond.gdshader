shader_type spatial;
render_mode shadows_disabled;
// Still water: a lake in a park, a warm spring, a harbour at night. The sky lies on it,
// broken by small rings of wind; lamps of the place are given as streaks by `glow`.
uniform vec3 shallow : source_color = vec3(0.36, 0.62, 0.58);
uniform vec3 deep : source_color = vec3(0.07, 0.25, 0.30);
uniform vec3 solar = vec3(-.02, .128, -1.);
uniform float daylight = 0.;
uniform float night = 0.;
uniform float calm = 1.0;       // 0 choppy, 1 still
uniform vec4 bed = vec4(0.0, 0.0, 9999.0, 9999.0); // middle and radii: shallow at the rim
uniform vec3 glow : source_color = vec3(0.0);
varying vec3 pos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float wave(vec2 p, float t) { return noise(p * 0.9 + vec2(t * 0.22, t * 0.13)) * 0.55 + noise(p * 2.3 - vec2(t * 0.31, -t * 0.22)) * 0.3 + noise(p * 6.1 + vec2(t * 0.5, t * 0.6)) * 0.15; }
void vertex() { pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment() {
	vec2 p = pos.xz;
	float t = mod(TIME, 3600.0), e = 0.12, rough = mix(1.0, 0.35, calm);
	float h = wave(p, t);
	vec3 n = normalize(vec3((h - wave(p + vec2(e, 0.0), t)) * rough * 2.0, 1.0, (h - wave(p + vec2(0.0, e), t)) * rough * 2.0));
	vec3 d = normalize(pos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(d, n); r.y = abs(r.y);
	float up = smoothstep(0.0, 0.55, r.y);
	vec3 dusk = mix(vec3(.96, .56, .38), vec3(.40, .34, .52), up);
	vec3 noon = mix(vec3(.72, .85, .92), vec3(.26, .50, .78), up);
	vec3 dark = mix(vec3(.10, .12, .22), vec3(.02, .03, .09), up);
	vec3 sky = mix(mix(dusk, noon, daylight), dark, night);
	float rim = clamp(length((p - bed.xy) / bed.zw), 0.0, 1.0);
	vec3 body = mix(deep, shallow, smoothstep(0.72, 1.0, rim + (h - 0.5) * 0.08));
	body *= mix(mix(0.75, 1.0, daylight), 0.30, night);
	float grazing = 0.06 + 0.94 * pow(1.0 - clamp(dot(-d, n), 0.0, 1.0), 4.0);
	vec3 col = mix(body, sky, clamp(grazing, 0.0, 0.92));
	float sun = pow(max(dot(r, normalize(solar)), 0.0), 260.0) * (1.0 - night), moon = pow(max(dot(r, -normalize(solar)), 0.0), 180.0) * night;
	col += mix(vec3(1., .6, .3), vec3(1.), daylight) * sun * 1.4 + vec3(.6, .7, .95) * moon * 0.8;
	col += glow * night * smoothstep(0.62, 0.92, noise(vec2(p.x * 2.4, p.y * 0.35) + vec2(0.0, t * 0.3)) * (0.6 + 0.6 * h)) * 0.5;
	ALBEDO = col * 0.55;
	EMISSION = col * 0.45;
	ROUGHNESS = 0.25;
	SPECULAR = 0.25;
}

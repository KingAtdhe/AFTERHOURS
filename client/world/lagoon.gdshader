shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
// Beach water: clear and shallow at the sand, deep further out, with waves that
// run up the shore and leave foam. The shore lies along X at z = -13.9.
varying vec3 pos;
uniform vec3 solar = vec3(-.02, .128, -1.);
uniform float daylight = 0.;
uniform float night = 0.;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }

void fragment() {
	vec2 p = pos.xz;
	float t = mod(TIME, 3600.0);
	vec3 d = normalize(pos - CAMERA_POSITION_WORLD);
	float grazing = pow(1.0 - abs(d.y), 5.0);
	float wander = noise(vec2(p.x * 0.35, t * 0.10)) + 0.35 * noise(vec2(p.x * 1.3, t * 0.2 + 7.0));
	float swash = 0.55 * sin(t * 0.55) + 0.8 * wander - 0.45;
	float out_ = -13.75 - p.y + swash;              // metres from the moving waterline
	float depth = clamp(-13.9 - p.y, 0.0, 200.0);
	float ripple = noise(p * vec2(1.7, 3.6) + vec2(t * 0.35, t * 0.8)) + 0.6 * noise(p * vec2(4.1, 8.3) - vec2(t * 0.5, -t * 1.1));
	vec3 shallow = mix(vec3(0.42, 0.55, 0.56), vec3(0.22, 0.80, 0.78), daylight);
	vec3 middle = mix(vec3(0.14, 0.34, 0.46), vec3(0.03, 0.52, 0.66), daylight);
	vec3 deep = mix(vec3(0.07, 0.14, 0.27), vec3(0.01, 0.25, 0.46), daylight);
	shallow = mix(shallow, vec3(0.06, 0.14, 0.20), night);
	middle = mix(middle, vec3(0.025, 0.07, 0.14), night);
	deep = mix(deep, vec3(0.012, 0.03, 0.08), night);
	vec3 col = mix(shallow, middle, smoothstep(0.5, 7.0, depth + ripple));
	col = mix(col, deep, smoothstep(6.0, 34.0, depth + ripple * 3.0));
	vec3 sky = mix(mix(vec3(0.92, 0.50, 0.36), vec3(0.62, 0.82, 0.92), daylight), vec3(0.09, 0.12, 0.24), night);
	col = mix(col, sky, grazing * 0.75 * smoothstep(1.0, 9.0, depth));
	col *= 0.90 + 0.16 * ripple;
	// Sun or moon path.
	float path = pow(max(dot(normalize(d.xz), normalize(solar.xz + vec2(.0001))), 0.), 60.);
	float moon = pow(max(dot(normalize(d.xz), -normalize(solar.xz + vec2(.0001))), 0.), 60.);
	float glint = smoothstep(1.02, 1.35, ripple);
	col += (mix(vec3(1., .5, .2), vec3(1.), daylight) * path * (1.0 - night) + vec3(.6, .75, 1.) * moon * night * 0.7) * glint * (0.35 + 0.65 * grazing);
	col += vec3(0.5) * daylight * smoothstep(1.25, 1.5, ripple) * 0.4;
	// Foam: the lip of the wave, its lace, and two rollers on the way in.
	float lace = noise(p * 5.0 + vec2(0.0, t * 0.3)) * 0.6 + noise(p * 11.0) * 0.4;
	float lip = smoothstep(0.0, 0.05, out_) * (1.0 - smoothstep(0.10, 0.34, out_ + 0.25 * (lace - 0.5)));
	float veil = (1.0 - smoothstep(0.2, 1.9, out_)) * smoothstep(0.50, 0.62, lace) * 0.75;
	float roller = 0.0;
	for (int i = 0; i < 2; i++) {
		float u = fract(t * 0.055 + float(i) * 0.5);
		float at = mix(9.0, 0.6, u) + 1.4 * noise(vec2(p.x * 0.22 + float(i) * 9.0, t * 0.05));
		float w = abs(depth - at);
		roller += (1.0 - smoothstep(0.0, 0.16 + 0.22 * lace, w)) * smoothstep(0.0, 0.35, u) * smoothstep(0.35, 0.55, lace + 0.25 * noise(vec2(p.x * 0.6, t * 0.1)));
	}
	float foam = clamp(lip + veil + roller * 0.8, 0.0, 1.0);
	vec3 white = mix(mix(vec3(0.95, 0.80, 0.72), vec3(0.98, 1.0, 1.0), daylight), vec3(0.34, 0.40, 0.54), night);
	col = mix(col, white, foam);
	vec3 haze = sky;
	col = mix(col, haze, smoothstep(50.0, 170.0, distance(CAMERA_POSITION_WORLD, pos)));
	ALBEDO = col;
	ALPHA = smoothstep(0.0, 0.04, out_) * clamp(max(0.30 + depth * 0.14, foam), 0.0, 1.0);
}

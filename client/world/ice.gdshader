shader_type spatial;
// A frozen lake: clear blue depth, white cracks, the marks of skates, and the sky in it.
uniform vec3 solar = vec3(-.02, .128, -1.);
uniform float daylight = 0.;
uniform float night = 0.;
varying vec3 pos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec2 spot(vec2 c) { return c + vec2(hash(c), hash(c + 7.7)) * 0.86 + 0.07; }
void vertex() { pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment() {
	vec2 p = pos.xz;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - pos);
	float cloud = noise(p * 0.45) * 0.6 + noise(p * 1.4) * 0.4;
	// Cracks: borders between large irregular cells.
	vec2 q = p * 0.42 + vec2(noise(p * 1.1), noise(p * 1.1 + 9.0)) * 0.35, c = floor(q);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		float d = distance(q, spot(c + vec2(float(x), float(y))));
		if (d < a) { b = a; a = d; } else if (d < b) b = d;
	}
	float crack = (1.0 - smoothstep(0.0, 0.028, b - a)) * smoothstep(0.35, 0.6, noise(p * 0.7 + 3.0));
	// Skate marks: long thin arcs, more of them near the middle.
	float marks = 0.0;
	for (int i = 0; i < 5; i++) {
		float f = float(i);
		vec2 m = vec2(hash(vec2(f, 1.0)), hash(vec2(f, 2.0))) * 6.0 - 3.0 + vec2(12.4, -3.0);
		float r = 2.0 + 2.6 * hash(vec2(f, 3.0));
		marks += (1.0 - smoothstep(0.0, 0.022, abs(distance(p, m) - r))) * smoothstep(0.45, 0.7, noise(p * 0.9 + f * 5.0));
	}
	vec3 deep = mix(vec3(.16, .30, .40), vec3(.38, .56, .66), cloud);
	vec3 pale = vec3(.80, .92, .98);
	vec3 col = mix(deep, pale, smoothstep(0.35, 0.95, cloud) * 0.75);
	col = mix(col, pale, clamp(crack * 0.75 + marks * 0.45, 0.0, 1.0));
	float grazing = pow(1.0 - clamp(eye.y, 0.0, 1.0), 4.0);
	vec3 sky = mix(mix(vec3(.93, .56, .42), vec3(.66, .84, .96), daylight), vec3(.10, .14, .30), night);
	col = mix(col, sky, grazing * 0.65);
	ALBEDO = col;
	ROUGHNESS = 0.16 + 0.35 * cloud;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}

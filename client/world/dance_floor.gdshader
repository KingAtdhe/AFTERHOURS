shader_type spatial;
// Tiles of light under milk glass. They change on the beat of the music that plays
// (global time when there is none).
uniform float tiles = 6.0;
uniform vec2 size = vec2(2.4);
uniform float beat = -1.0;
varying vec3 spot;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }
void vertex() { spot = VERTEX; }
void fragment() {
	vec2 p = (spot.xz / size + 0.5) * tiles;
	vec2 cell = floor(p), f = fract(p);
	float time = beat >= 0.0 ? beat : TIME * 1.6;
	float now = floor(time), since = fract(time);
	float hue = hash(cell + floor(now * 0.5) * 7.1);
	vec3 tone = hue < 0.3 ? vec3(1.0, 0.25, 0.55) : hue < 0.55 ? vec3(0.25, 0.75, 1.0) : hue < 0.75 ? vec3(0.84, 1.0, 0.38) : hue < 0.9 ? vec3(0.62, 0.38, 1.0) : vec3(1.0, 0.72, 0.30);
	float lit = 0.35 + 0.65 * step(0.45, hash(cell * 3.7 + now)) * exp(-1.6 * since);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float pane = smoothstep(0.03, 0.055, edge);
	float glow = 1.0 - 0.45 * length(f - 0.5);
	bool top = spot.y > 0.0 && abs(NORMAL.y) >= 0.0;
	vec3 col = tone * lit * glow;
	ALBEDO = mix(vec3(0.05), col * 0.5, pane);
	EMISSION = col * pane * 0.85;
	ROUGHNESS = 0.18;
}

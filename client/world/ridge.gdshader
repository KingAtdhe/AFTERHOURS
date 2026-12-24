shader_type spatial;
render_mode unshaded, cull_disabled;
// Hills and mountains around a place. COLOR.r is how high up the slope a corner lies,
// COLOR.g which range it belongs to: far ranges sink into the haze.
uniform vec3 low : source_color = vec3(0.3, 0.42, 0.3);
uniform vec3 high : source_color = vec3(0.95, 0.96, 1.0);
uniform vec3 rock : source_color = vec3(0.42, 0.42, 0.48);
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 haze : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 solar = vec3(0.0, 0.7, -0.7);
uniform float line = 0.5;  // where the snow or the meadow begins
uniform float cragged = 1.0;
varying vec3 world;
varying vec3 facing;
varying vec2 where_;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; facing = MODEL_NORMAL_MATRIX * NORMAL; where_ = COLOR.rg; }
void fragment() {
	vec3 n = normalize(facing);
	float turn = atan(world.x, world.z) * 40.0;
	// Gullies run down the slope; the wide shapes come first, fine rock last.
	float grain = noise(vec2(turn * 0.55 + world.y * 0.05, world.y * 0.11)) * 0.55 + noise(vec2(turn * 1.9 - world.y * 0.12, world.y * 0.20)) * 0.30 + noise(vec2(turn * 6.0, world.y * 0.8)) * 0.15;
	float sun = clamp(dot(n, normalize(solar + vec3(0.0, 0.35, 0.0))) * 0.55 + 0.55, 0.0, 1.0);
	float up = smoothstep(line - 0.10, line + 0.12, where_.x + (grain - 0.5) * 0.45);
	vec3 col = mix(low * (0.75 + 0.5 * grain), high * mix(vec3(0.66, 0.74, 0.92), vec3(1.0), sun), up);
	float bare = smoothstep(0.50, 0.70, grain + 0.16 * (1.0 - sun) + 0.12 * (1.0 - where_.x)) * cragged * up;
	col = mix(col, rock * (0.7 + 0.5 * sun), bare * 0.75);
	ALBEDO = mix(col * light * (0.72 + 0.38 * sun), haze, where_.y);
}

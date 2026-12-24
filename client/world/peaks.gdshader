shader_type spatial;
render_mode unshaded;
// Snowy mountains and far woods outside Pine Lodge. White instances are snow, dark ones trees.
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 haze : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 solar = vec3(0.0, 0.7, -0.7);
uniform float night = 0.0;
uniform float green = 0.0; // 1: grass and leaves instead of snow
uniform vec3 meadow : source_color = vec3(0.4, 0.5, 0.25);
varying vec3 world;
varying vec3 facing;
varying vec3 tint;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; facing = MODEL_NORMAL_MATRIX * NORMAL; tint = COLOR.rgb; }
void fragment() {
	vec3 n = normalize(facing);
	float far = clamp((-world.z - 20.0) / 150.0, 0.0, 1.0), grain = noise(world.xz * .55) * .5 + noise(world.xz * 1.9 + world.y) * .3 + noise(world.xy * 5.0) * .2;
	float sun = clamp(dot(n, normalize(solar + vec3(0.0, .25, .55))) * .75 + .35, 0.0, 1.0);
	vec3 snow = mix(vec3(.50, .60, .80), vec3(.97, .96, .95), sun);
	snow = mix(snow, meadow * (.55 + .55 * sun) * (.82 + .36 * grain), green * (1.0 - .85 * smoothstep(24.0, 38.0, world.y)));
	float steep = smoothstep(.80, .58, n.y + (grain - .5) * .35) * smoothstep(-.4, 6.0, world.y);
	vec3 col = mix(snow, mix(vec3(.17, .18, .23), vec3(.40, .37, .37), sun) * (.7 + .6 * grain), steep);
	vec3 leaves = mix(vec3(.80, .86, .94), mix(vec3(.16, .26, .12), meadow, .55), green);
	if (tint.r < .5) col = mix(vec3(.05, .10, .10), leaves, smoothstep(.45, .8, grain + .25 * sun - .05)) * (.55 + .5 * sun);
	ALBEDO = mix(col * light, haze, far * .62);
}

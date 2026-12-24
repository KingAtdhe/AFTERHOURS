shader_type spatial;
render_mode unshaded;
// Distant buildings. The facade image is a 4 by 4 window grid; at night each
// window decides from its own cell whether somebody is home.
uniform sampler2D surface : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 metres = vec2(12.8);
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 haze : source_color = vec3(0.8, 0.6, 0.6);
uniform float haze_amount = 0.35;
uniform float night = 0.0;
uniform float snow = 0.0;
uniform vec3 roof = vec3(0.22); // brighter with snow on it
varying vec3 world;
varying vec3 facing;
varying vec3 tint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	tint = COLOR.rgb;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 a = abs(n);
	vec3 col;
	if (a.y > max(a.x, a.z)) {
		col = mix(roof, vec3(0.82, 0.87, 0.95), snow) * light;
	} else {
		vec2 uv = (a.x > a.z ? vec2(world.z, -world.y) : vec2(world.x, -world.y)) / metres;
		vec3 base = texture(surface, uv).rgb;
		vec2 cell = floor(uv * 4.0);
		float home = fract(sin(dot(cell + floor(a.x * 9.0), vec2(127.1, 311.7))) * 43758.5);
		float glass = smoothstep(0.02, 0.10, base.b - base.r + 0.03) + (1.0 - smoothstep(0.05, 0.16, dot(base, vec3(0.333))));
		glass = clamp(glass, 0.0, 1.0);
		col = base * pow(tint, vec3(2.2)) * light * (a.x > a.z ? 0.80 : 1.0);
		vec3 lamp = mix(vec3(1.0, 0.58, 0.25), vec3(1.0, 0.80, 0.55), fract(home * 7.0));
		col += lamp * glass * step(0.55, home) * night * 0.75;
	}
	ALBEDO = mix(col, haze, haze_amount);
}

shader_type spatial;
// World-space projection for the instanced city: every box, whatever its scale,
// shows the texture at real size. One projection per pixel, not three, so it
// stays cheap on phones. Instance colour tints the texture.
uniform sampler2D surface : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec2 metres = vec2(2.0);
uniform float rough = 0.85;
uniform float depth = 0.8;
uniform float snow = 0.0;     // winter: lies on what faces the sky, thin where people walk
uniform vec4 paint = vec4(1.0); // sRGB, for single boxes without instance colour
varying vec3 world;
varying vec3 facing;
varying vec3 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	tint = COLOR.rgb * paint.rgb;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 a = abs(n);
	vec2 uv;
	vec3 across;
	vec3 down;
	if (a.y > a.x && a.y > a.z) {
		uv = world.xz; across = vec3(1.0, 0.0, 0.0); down = vec3(0.0, 0.0, 1.0);
	} else if (a.x > a.z) {
		uv = vec2(-world.z * sign(n.x), -world.y); across = vec3(0.0, 0.0, -sign(n.x)); down = vec3(0.0, -1.0, 0.0);
	} else {
		uv = vec2(world.x * sign(n.z), -world.y); across = vec3(sign(n.z), 0.0, 0.0); down = vec3(0.0, -1.0, 0.0);
	}
	uv /= metres;
	vec3 linear_tint = pow(tint, vec3(2.2));
	ALBEDO = texture(surface, uv).rgb * linear_tint;
	vec2 bump = (texture(relief, uv).xy * 2.0 - 1.0) * depth;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + across * bump.x - down * bump.y, 0.0)).xyz);
	if (snow > 0.0) {
		float lie = noise(world.xz * 0.34) * 0.55 + noise(world.xz * 1.3 + 7.0) * 0.3 + noise(world.xz * 5.0) * 0.15;
		float trodden = (1.0 - smoothstep(1.4, 3.4, abs(world.x))) * step(world.y, 0.2) * 0.16;
		float cover = smoothstep(0.38, 0.56, lie - trodden + 0.10 * step(0.2, world.y)) * smoothstep(0.55, 0.85, n.y);
		ALBEDO = mix(ALBEDO, vec3(0.80, 0.85, 0.93) * (0.88 + 0.16 * noise(world.xz * 9.0)), cover * snow);
	}
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}

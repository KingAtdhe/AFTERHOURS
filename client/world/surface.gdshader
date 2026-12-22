shader_type spatial;
// World-space projection for the instanced city: every box, whatever its scale,
// shows the texture at real size. One projection per pixel, not three, so it
// stays cheap on phones. Instance colour tints the texture.
uniform sampler2D surface : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec2 metres = vec2(2.0);
uniform float rough = 0.85;
uniform float depth = 0.8;
uniform vec4 paint = vec4(1.0); // sRGB, for single boxes without instance colour
varying vec3 world;
varying vec3 facing;
varying vec3 tint;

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
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}

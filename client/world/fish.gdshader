shader_type spatial;
render_mode cull_disabled;
// A shoal in one draw call: every fish follows its own slow loop. INSTANCE_CUSTOM:
// phase, height in the tank, depth, pace.
uniform vec3 room = vec3(1.0, 0.35, 0.3);
varying vec3 tint;
varying float back;

vec3 path(vec4 c, float t) {
	float a = t * 0.16 * c.a + c.r * 6.283;
	return vec3(sin(a) * 0.5 * room.x, 0.10 + c.g * room.y * 0.85 + 0.02 * sin(a * 3.0 + c.b * 9.0), cos(a) * 0.5 * room.z * (0.35 + 0.6 * c.b) + 0.03);
}

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	vec3 at = path(c, TIME);
	vec3 ahead = normalize(path(c, TIME + 0.12) - at + vec3(0.0001));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	vec3 up = cross(ahead, side);
	float size = length(MODEL_MATRIX[0].xyz) * 0.0 + 1.0;
	vec3 v = VERTEX;
	// The wave of swimming runs from the head to the tail.
	v.x += sin(TIME * 9.0 * c.a + v.z * 5.0 + c.r * 20.0) * 0.10 * (v.z + 0.5) * (v.z + 0.5);
	back = v.y;
	float scale = length(INSTANCE_CUSTOM) * 0.0 + 1.0;
	VERTEX = v;
	tint = COLOR.rgb;
	// The instance only scales; turn and place are made here, in the space of the tank.
	mat3 turn = mat3(side, up, -ahead);
	VERTEX = turn * v * size * scale;
	NORMAL = turn * NORMAL;
	at /= max(length(vec3(MODEL_MATRIX[0][0], MODEL_MATRIX[1][0], MODEL_MATRIX[2][0])), 0.0001);
	VERTEX += at;
}

void fragment() {
	ALBEDO = tint * (0.62 + 0.9 * clamp(back + 0.12, 0.0, 0.5));
	ROUGHNESS = 0.35;
	EMISSION = tint * 0.18;
}

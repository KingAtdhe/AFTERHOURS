shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The glow around a bulb at night: a soft disc that always faces the eye.
uniform float speed = 1.0;
uniform float power = 1.0;
varying vec3 tint;
varying float lit;
void vertex() {
	tint = COLOR.rgb;
	float k = float(INSTANCE_ID);
	lit = speed > 1.2 ? 0.35 + 0.65 * smoothstep(-0.2, 0.5, sin(TIME * speed * 2.0 - k * 1.05)) : 0.85;
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * size, 0.06, 0.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float soft = pow(max(1.0 - r, 0.0), 2.2);
	ALBEDO = pow(tint, vec3(2.2)) * soft * lit * power * 0.85;
}

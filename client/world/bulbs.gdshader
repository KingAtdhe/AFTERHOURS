shader_type spatial;
render_mode unshaded, shadows_disabled;
// Fairground bulbs. Each one breathes in its own time, or a light runs along the line.
uniform float speed = 1.0;
varying vec3 tint;
varying float lit;
void vertex() {
	tint = COLOR.rgb;
	float k = float(INSTANCE_ID);
	lit = speed > 1.2 ? 0.45 + 0.55 * smoothstep(-0.2, 0.5, sin(TIME * speed * 2.0 - k * 1.05)) : 0.82 + 0.18 * sin(TIME * (0.8 + fract(k * 0.37)) * max(speed, 0.0) + k * 2.4);
}
void fragment() {
	float middle = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = pow(tint, vec3(2.2)) * (0.55 + 0.75 * middle) * lit + vec3(0.35, 0.30, 0.20) * pow(middle, 6.0) * lit;
}

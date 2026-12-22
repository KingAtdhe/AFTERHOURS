shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;
// Placement marker: rounded frame with a faint fill, sized in metres.
uniform vec2 size = vec2(1.0);
uniform vec4 tint : source_color = vec4(0.84, 1.0, 0.38, 1.0);

void fragment() {
	vec2 p = abs((UV - 0.5) * size) - size * 0.5 + 0.10;
	float edge = length(max(p, 0.0)) + min(max(p.x, p.y), 0.0) - 0.08;
	float line = 1.0 - smoothstep(0.0, 0.02, abs(edge) - 0.022);
	float fill = 1.0 - smoothstep(-0.02, 0.0, edge);
	ALBEDO = tint.rgb;
	ALPHA = max(line, fill * 0.16);
}

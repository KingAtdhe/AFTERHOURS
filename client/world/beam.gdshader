shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0);
varying float along;
void vertex() { along = 1.0 - UV.y * 2.0; along = 0.5 - VERTEX.y / 3.1; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	ALBEDO = tint * edge * 0.34 * pow(1.0 - along, 1.3);
}

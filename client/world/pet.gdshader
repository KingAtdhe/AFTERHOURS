shader_type spatial;
// Fur. The mask says where the coat may take another colour (red), how light it
// usually is (alpha) and where the eyes are: blue runs from the lower to the upper lid.
uniform sampler2D surface : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D mask : filter_linear;
uniform vec4 coat : source_color = vec4(0.0);
uniform vec4 skin : source_color = vec4(0.45, 0.36, 0.30, 1.0);
uniform float lids = 0.0;

void fragment() {
	vec3 col = texture(surface, UV).rgb;
	vec4 part = texture(mask, UV);
	float light = dot(pow(col, vec3(2.2)), vec3(0.3, 0.55, 0.15));
	float share = min(light / pow(max(part.a, 0.05), 2.2), 2.6);
	vec3 dyed = pow(pow(coat.rgb, vec3(2.2)) * share, vec3(0.4545));
	col = mix(col, min(dyed, vec3(1.0)), smoothstep(0.35, 0.65, part.r) * coat.a);
	if (part.b > 0.08) {
		float edge = 1.0 - lids;
		float lid = smoothstep(edge - 0.02, edge + 0.04, (part.b - 0.1) / 0.9);
		vec3 fur = mix(skin.rgb, coat.rgb * 0.8, coat.a);
		vec3 seam = fur * (1.0 - 0.65 * smoothstep(0.16, 0.0, abs((part.b - 0.1) / 0.9 - edge - 0.05)));
		col = mix(col, seam, lid * step(0.02, lids));
	}
	ALBEDO = col;
	NORMAL_MAP = texture(relief, UV).xyz;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = part.b > 0.08 && lids < 0.5 ? 0.15 : 0.9;
	SPECULAR = 0.3;
	RIM = 0.35;
	RIM_TINT = 0.7;
}

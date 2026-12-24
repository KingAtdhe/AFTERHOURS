shader_type spatial;
// A piece of furniture in other colours. `mask` (tools/build_paint.py) says what is
// fabric (red, half red: linen), wood (green), metal (blue) or paint (only alpha) and
// how light it usually is, so folds, seams and grain stay as they were modelled.
uniform sampler2D surface : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D rm : hint_default_white, filter_linear_mipmap;
uniform sampler2D glow : hint_default_black, source_color, filter_linear_mipmap;
uniform sampler2D mask : filter_linear;
uniform float rough = 1.0;
uniform float metal = 1.0;
uniform float bump = 1.0;
// Alpha 1: this part is dyed.
uniform vec4 fabric : source_color = vec4(0.0);
uniform vec4 wood : source_color = vec4(0.0);
uniform vec4 steel : source_color = vec4(0.0);
uniform vec4 paint : source_color = vec4(0.0);
uniform float linen = 0.0;    // 1: the linen of this piece is its fabric
uniform int cloth = 0;        // 0 as it is, 1 velvet, 2 leather, 3 satin
uniform float shine = 0.3;    // roughness of the metal

vec3 dyed(vec4 dye, float share) { return pow(pow(dye.rgb, vec3(2.2)) * share, vec3(0.4545)); }

void fragment() {
	// The Compatibility renderer shades in display space: measure in linear light.
	vec3 shown = texture(surface, UV).rgb;
	vec4 part = texture(mask, UV);
	float light = dot(pow(shown, vec3(2.2)), vec3(0.3, 0.55, 0.15));
	float share = min(light / pow(max(part.a, 0.03), 2.2), 2.4);
	vec3 packed = texture(rm, UV).rgb;
	float r = packed.g * rough, m = packed.b * metal;
	float f = smoothstep(0.7, 0.9, part.r) + linen * smoothstep(0.3, 0.45, part.r) * (1.0 - smoothstep(0.7, 0.9, part.r));
	f = min(f, 1.0);
	float w = smoothstep(0.4, 0.6, part.g), s = smoothstep(0.4, 0.6, part.b);
	float p = smoothstep(0.01, 0.03, part.a) * (1.0 - min(1.0, part.r * 4.0 + part.g + part.b));
	vec3 col = shown;
	col = mix(col, dyed(fabric, cloth == 2 ? mix(1.0, share, 0.75) : share), f * fabric.a);
	col = mix(col, dyed(wood, share), w * wood.a);
	col = mix(col, dyed(steel, mix(1.0, share, 0.6)), s * steel.a);
	col = mix(col, dyed(paint, share), p * paint.a);
	r = mix(r, shine, s * steel.a);
	m = mix(m, 0.75, s * steel.a);
	float touched = f * float(cloth > 0);
	if (cloth == 1) {
		// The pile of velvet is light at the rim and dark where one looks into it.
		float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
		col = mix(col, col * (0.80 + 1.0 * rim), touched);
	}
	r = mix(r, cloth == 1 ? 0.85 : cloth == 2 ? 0.42 : 0.30, touched);
	m = mix(m, 0.0, max(touched, f * fabric.a));
	ALBEDO = min(col, vec3(1.0));
	NORMAL_MAP = texture(relief, UV).xyz;
	NORMAL_MAP_DEPTH = bump * mix(1.0, 0.6, touched);
	ROUGHNESS = r;
	METALLIC = m;
	EMISSION = texture(glow, UV).rgb * 1.15;
}

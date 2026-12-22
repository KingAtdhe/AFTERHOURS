shader_type spatial;
// Colour variant of a modelled piece: redyes only its fabric and leaves wood,
// linen and metal as they are. Fabric is found by hue, light and shade are kept.
uniform sampler2D surface : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D rm : filter_linear_mipmap;
uniform vec3 dye : source_color;
uniform float level = 0.1; // mean linear lightness of the original fabric
uniform float warm = 1.0; // 1: orange fabric, 0: green fabric

void fragment() {
	// The Compatibility renderer shades in display space: measure in linear light.
	vec3 shown = texture(surface, UV).rgb;
	vec3 base = pow(shown, vec3(2.2));
	float light = dot(base, vec3(0.3, 0.55, 0.15));
	float hue = warm > 0.5 ? (base.r - max(base.g, base.b) * 1.9) : (base.g - max(base.r, base.b) * 1.25);
	float cloth = smoothstep(0.0, 0.035, hue);
	ALBEDO = mix(shown, pow(pow(dye, vec3(2.2)) * light / level, vec3(0.4545)), cloth);
	NORMAL_MAP = texture(relief, UV).xyz;
	vec3 packed = texture(rm, UV).rgb;
	ROUGHNESS = packed.g;
	METALLIC = packed.b * (1.0 - cloth);
}

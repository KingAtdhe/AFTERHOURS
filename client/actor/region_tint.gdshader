shader_type spatial;
// Gives one Studio character another skin, hair, shirt and trouser colour at draw
// time, so residents share the textures of the two models. See tools/region_mask.py.
uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D regions : hint_default_black, filter_linear_mipmap;
uniform vec3 usual = vec3(0.76, 0.19, 0.16); // mean brightness of top, trousers, hair (sRGB)
uniform vec4 top : source_color = vec4(0.0);  // alpha 0 keeps the original
uniform vec4 bottom : source_color = vec4(0.0);
uniform vec4 hair : source_color = vec4(0.0);
uniform vec3 skin = vec3(1.0);

vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(.41667)) - .055, step(.0031308, c)); }
vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); }
vec3 dye(vec3 raw, vec4 want, float mean, float mask) {
	float fold = dot(raw, vec3(.299, .587, .114)) / mean;
	vec3 base = to_srgb(want.rgb);
	vec3 fresh = base * pow(fold, fold > 1.0 ? .7 : 1.0);
	fresh /= max(1.0, max(fresh.r, max(fresh.g, fresh.b)));
	return mix(raw, fresh, mask * step(.5, want.a));
}

void fragment() {
	vec4 m = texture(regions, UV);
	m.a = clamp((m.a - .25) / .75, 0.0, 1.0);
	vec3 c = to_srgb(texture(albedo, UV).rgb);
	c = dye(c, top, usual.x, m.r);
	c = dye(c, bottom, usual.y, m.g);
	c = dye(c, hair, usual.z, m.b);
	c = mix(c, pow(c, mix(vec3(1.0), 1.0 / skin, .35)) * mix(vec3(1.0), skin, .75), m.a);
	ALBEDO = to_linear(clamp(c, 0.0, 1.0));
	vec3 rm = texture(surface, UV).rgb;
	ROUGHNESS = rm.g;
	METALLIC = rm.b;
	NORMAL_MAP = texture(relief, UV).rgb;
}

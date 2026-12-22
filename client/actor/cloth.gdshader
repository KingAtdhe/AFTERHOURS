shader_type spatial;
render_mode cull_disabled;
// Recolours one cloth of a garment at draw time. Folds and wear stay, because only
// the average colour is exchanged; buttons, stitching, zips and linings of another
// hue are left alone. `region` limits it to a painted area (hair on a whole body).
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D region : hint_default_white, filter_linear_mipmap;
// Both as plain sRGB numbers, compared with the texture in the same space.
uniform vec3 cloth = vec3(.5);
uniform vec3 dye = vec3(.5);
uniform vec2 keep = vec2(9.0, 10.0); // hue distance where other materials begin and end
uniform float depth = 1.0; // contrast of the folds
uniform float sheen_cut = 0.0;

vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(.41667)) - .055, step(.0031308, c)); }
vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); }

void fragment() {
	// The Compatibility renderer works on sRGB numbers throughout, the others on linear ones.
	vec3 raw = texture(albedo, UV).rgb;
	if (!OUTPUT_IS_SRGB) raw = to_srgb(raw);
	vec3 from = cloth;
	vec3 want = dye;
	float light = dot(raw, vec3(.3333));
	float usual = dot(from, vec3(.3333));
	float hue = length(raw / max(light, .02) - from / usual);
	// Near black there is no reliable hue: count it as cloth.
	float mine = 1.0 - smoothstep(keep.x, keep.y, hue * smoothstep(.02, .10, light));
	mine *= texture(region, UV).r;
	float fold = pow(light / usual, depth);
	// Highlights move towards white instead of clipping one channel.
	vec3 fresh = fold <= 1.0 ? want * fold : mix(want, vec3(1.0), clamp((fold - 1.0) * .45, 0.0, .8));
	vec3 shown = clamp(mix(raw, fresh, mine), 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? shown : to_linear(shown);
	vec3 rm = texture(surface, UV).rgb;
	ROUGHNESS = min(1.0, rm.g + sheen_cut);
	METALLIC = rm.b;
	NORMAL_MAP = texture(relief, UV).rgb;
}

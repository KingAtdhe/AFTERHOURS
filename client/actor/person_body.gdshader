shader_type spatial;
// The body of a person: the same skin as the face, and a plain fitted top and
// shorts that are always painted on. regions.r is the distance inside that layer.
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D regions : hint_default_black, filter_linear_mipmap; // layer, palms and soles
uniform vec3 tone = vec3(.75, .56, .45);
uniform vec3 palm = vec3(.80, .60, .50);
uniform vec3 layer = vec3(.80, .80, .79);
uniform float shorts_only = 0.0; // 1 under a dress or top with its own, lower neckline

const vec3 REF = vec3(.76863, .58039, .47843);
vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(.41667)) - .055, step(.0031308, c)); }
vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); }

void fragment() {
	vec3 raw = texture(detail, UV).rgb;
	if (!OUTPUT_IS_SRGB) raw = to_srgb(raw);
	vec2 part = texture(regions, UV).rg;
	float dark = 1.0 - dot(tone, vec3(.3333));
	vec3 way = raw / REF;
	way = pow(way, vec3(mix(1.0, .82, dark)));
	way = mix(way, vec3(dot(way, vec3(.3333))), clamp(dark * .55 - .1, 0.0, .5));
	vec3 c = mix(tone, palm, part.g * .85) * way;
	float soft = max(fwidth(part.r), .002);
	float cloth = smoothstep(.5 - soft, .5 + soft, part.r);
	float hem = smoothstep(.565, .550, part.r) * .12 + smoothstep(.016, .006, abs(part.r - .575)) * .16;
	float waist = texture(regions, UV).b; // 0 top, 1 shorts
	float soft_w = max(fwidth(waist), .002);
	cloth *= 1.0 - shorts_only * smoothstep(.5 + soft_w, .5 - soft_w, waist);
	vec3 shorts = layer * .62;
	vec3 fabric = mix(layer, shorts, smoothstep(.5 - soft_w, .5 + soft_w, waist)) * (1.0 - .16 * smoothstep(.030, .012, abs(waist - .47)));
	c = mix(c, fabric * (1.0 - hem), cloth);
	ALBEDO = OUTPUT_IS_SRGB ? clamp(c, 0.0, 1.0) : to_linear(clamp(c, 0.0, 1.0));
	ROUGHNESS = mix(.58, .88, cloth);
	SPECULAR = mix(.32, .22, cloth);
	NORMAL_MAP = texture(relief, UV).rgb;
}

shader_type spatial;
// The face of a person. The texture holds what makes this face different from
// plain skin (its difference from REF) and, in alpha, where its brows grow; the
// tone, lips, make-up, brows and beard are laid over it here. See tools/people_paint.py.
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D regions : hint_default_black, filter_linear_mipmap; // lips, cheeks, lids, beard
uniform sampler2D lines : hint_default_black, filter_linear_mipmap; // age, scalp
// Plain sRGB numbers.
uniform vec3 tone = vec3(.75, .56, .45);
uniform vec3 lip = vec3(.72, .42, .37);
uniform vec3 blush = vec3(.80, .45, .38);
uniform float flush = .16;
uniform vec4 lipstick = vec4(0.0);
uniform vec4 shadow = vec4(0.0);
uniform vec3 brow = vec3(.16, .11, .08);
uniform float brow_weight = 1.0;
uniform vec4 beard = vec4(0.0); // colour, density
uniform float beard_reach = 1.0; // 1 all of it, 0 only round the mouth
uniform vec4 stubble = vec4(0.0); // hair colour on the scalp, density
uniform float edge = 0.0; // how far the hair starts behind the painted hairline
uniform float freckles = 0.0;
uniform float age = 0.0;
uniform float gloss = 0.0;
uniform vec2 mouth = vec2(.5, .54);
uniform sampler2D marks : hint_default_black, filter_linear_mipmap; // field of the patches, beauty spots
uniform float patches = 0.0;
uniform float moles = 0.0;

const vec3 REF = vec3(.76863, .58039, .47843);
vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(.41667)) - .055, step(.0031308, c)); }
vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); }
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	vec4 raw = texture(detail, UV);
	if (!OUTPUT_IS_SRGB) raw.rgb = to_srgb(raw.rgb);
	vec4 part = texture(regions, UV);
	vec3 line = texture(lines, UV).rgb;
	float dark = 1.0 - dot(tone, vec3(.3333));
	vec3 way = raw.rgb / REF;
	// Dark skin shows light and shade more softly and hardly any redness of its own.
	way = pow(way, vec3(mix(1.0, .82, dark)));
	way = mix(way, vec3(dot(way, vec3(.3333))), clamp(dark * .55 - .1, 0.0, .5));
	vec3 base = mix(tone, blush, part.g * flush);
	vec3 mark = texture(marks, UV).rgb;
	if (patches > 0.0) base = mix(base, mix(tone, vec3(.965, .845, .770), .88), smoothstep(patches - .018, patches + .018, mark.r));
	base = mix(base, lip, part.r);
	base = mix(base, lipstick.rgb, smoothstep(.25, .7, part.r) * lipstick.a);
	base = mix(base, shadow.rgb, smoothstep(0.0, .9, part.b) * shadow.a * .55);
	vec3 c = base * way;
	// No skin is one colour: slow patches of warmth, and pores.
	float warm = noise(UV * 21.0) + .5 * noise(UV * 47.0) - .75;
	c *= vec3(1.0) + warm * vec3(.030, -.012, -.022) * (1.0 - dark * .5);
	float pore = noise(UV * 330.0) - .5;
	c *= 1.0 + pore * .035;
	// Freckles: small spots of uneven size over nose and cheeks.
	if (freckles > 0.0) {
		vec2 q = UV * vec2(150.0, 150.0) + noise(UV * 60.0) * 1.2;
		vec2 cell = floor(q);
		float size = hash(cell);
		vec2 off = vec2(hash(cell + 7.1), hash(cell + 3.7)) * .5 + .25;
		float spot = smoothstep(.10 + .22 * size, .02, length(fract(q) - off)) * step(.45, size);
		c *= 1.0 - spot * freckles * smoothstep(.02, .5, part.g + .5 * exp(-dot((UV - vec2(.5, .455)) * vec2(9, 13), (UV - vec2(.5, .455)) * vec2(9, 13)))) * vec3(.16, .26, .32);
	}
	c = mix(c, c * vec3(.34, .25, .22), mark.g * moles);
	c *= 1.0 - age * line.r * vec3(.30, .36, .38);
	float hair = noise(UV * vec2(900.0, 420.0));
	c = mix(c, brow * (.75 + .5 * hair), clamp(raw.a * brow_weight, 0.0, 1.0));
	if (beard.a > 0.0) {
		// Chin tuft and moustache, joined by a thin line: ellipses round the mouth.
		vec2 at = UV - mouth;
		float chin = 1.0 - smoothstep(.75, 1.15, length((at - vec2(0.0, .062)) / vec2(.040, .044)));
		float lip_hair = 1.0 - smoothstep(.75, 1.10, length((at - vec2(0.0, -.036)) / vec2(.070, .021)));
		float grow = part.a * mix(max(chin, lip_hair), 1.0, beard_reach);
		float strand = noise(UV * vec2(620.0, 260.0)) * .55 + noise(UV * vec2(240.0, 120.0)) * .45;
		float cover = clamp(grow * beard.a * 1.25 - (1.0 - grow) * .3 + (strand - .5) * .55 * (1.0 - abs(2.0 * grow * beard.a - 1.0) * .6), 0.0, 1.0) * smoothstep(.02, .2, grow);
		c = mix(c, beard.rgb * (.74 + .5 * strand), cover);
	}
	// The first hairs are fine and single, not a painted edge.
	float roots = noise(vec2(UV.x * 520.0, UV.y * 60.0)) * .6 + hair * .4;
	float grown = stubble.a * smoothstep(.40 + edge, .72 + edge, line.g + (roots - .5) * .34);
	c = mix(c, stubble.rgb * (.88 + .24 * hair), grown);
	c = clamp(c, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? c : to_linear(c);
	// Light that has gone through the skin: faces stay warm and readable at night.
	EMISSION = ALBEDO * vec3(1.0, .74, .60) * .085;
	ROUGHNESS = mix(.57 + pore * .14, .40 - gloss * .16, smoothstep(.3, .8, part.r));
	ROUGHNESS = mix(ROUGHNESS, .9, grown);
	SPECULAR = .32 * (1.0 - grown * .8);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
}

void light() {
	// Skin is soft: light creeps round it, and a cast shadow is never quite black.
	float shade = LIGHT_IS_DIRECTIONAL ? mix(.42, 1.0, ATTENUATION) : ATTENUATION;
	float lit = clamp(dot(NORMAL, LIGHT) * .80 + .20, 0.0, 1.0);
	vec3 warm = mix(vec3(1.0, .72, .60), vec3(1.0), smoothstep(.0, .45, lit * shade));
	DIFFUSE_LIGHT += lit * shade * warm * LIGHT_COLOR / PI;
	float shine = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(60.0, 10.0, ROUGHNESS));
	SPECULAR_LIGHT += shine * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT * (1.0 - ROUGHNESS) * .11;
}

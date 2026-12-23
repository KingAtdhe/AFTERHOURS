shader_type spatial;
render_mode cull_disabled;
// Generated hair of a person: its picture holds light and dark only, the colour is
// the player's. UV2: distance from the crown, number of the piece. TANGENT runs down.
uniform sampler2D strands : filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(.33, .19, .12);
uniform float loose = 1.0; // how much the tips move in the air

varying float along;
varying float piece;
varying vec3 flow;

vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); }

void vertex() {
	along = UV2.x;
	piece = UV2.y;
	float move = loose * along * along * .0045;
	VERTEX.x += move * sin(TIME * 1.7 + VERTEX.y * 9.0);
	VERTEX.z += move * .7 * cos(TIME * 1.3 + VERTEX.y * 7.0);
	flow = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
}

void fragment() {
	float light = texture(strands, UV).r * 2.0;
	vec3 n = normalize(NORMAL);
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n; // always towards the viewer: torn pieces have no reliable inside
	light = max(mix(1.0, light, 1.25), .52) * .86;
	vec3 c = clamp(tint * light * mix(.92, 1.14, along) * (.9 + .2 * piece), 0.0, 1.0);
	c = mix(c, c * vec3(1.08, .99, .90), smoothstep(.3, 1.0, along) * .6);
	if (!FRONT_FACING) c *= .9;
	ALBEDO = OUTPUT_IS_SRGB ? c : to_linear(c);
	ROUGHNESS = .55;
	SPECULAR = 0.0;
	AO = clamp(light, .6, 1.0);
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * .72 + .28, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
	// The band of light runs across the hairs, not across the surface.
	float s = dot(normalize(flow + NORMAL * .18), normalize(LIGHT + VIEW));
	float band = pow(max(0.0, 1.0 - s * s), 30.0) * smoothstep(-.1, .4, dot(NORMAL, LIGHT));
	SPECULAR_LIGHT += band * ATTENUATION * LIGHT_COLOR * (.05 + .45 * ALBEDO);
}

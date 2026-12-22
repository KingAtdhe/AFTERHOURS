shader_type spatial;
render_mode cull_disabled;
// Hair of a person: ribbons cut out of hair_strands.png, or round braids and locs
// (UV.x from 2). UV2: distance from the root, number of the lock.
uniform sampler2D strands : filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(.33, .19, .12);
uniform float loose = 1.0; // how much the tips move in the air

varying float lock_;
varying float along;
varying vec3 flow;

vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); }

void vertex() {
	along = UV2.x;
	lock_ = UV2.y;
	// A breath of air: only the free ends, never the roots. Costs one sine.
	float move = loose * along * along * .0045;
	VERTEX.x += move * sin(TIME * 1.7 + lock_ * 5.0 + VERTEX.y * 9.0);
	VERTEX.z += move * .7 * cos(TIME * 1.3 + lock_ * 7.0);
	flow = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
}

void fragment() {
	float light;
	vec3 n = normalize(NORMAL);
	if (UV.x < 1.5) {
		vec3 s = texture(strands, UV).rgb;
		// Roots start full; the tips thin out.
		if (s.g < mix(.30, .55, along)) discard;
		if (s.r < .92 * (1.0 - smoothstep(.0, .045, along))) discard; // hairs leave the skin one by one, not as a cut edge
		light = s.r * 1.55;
		n = normalize(n + normalize(cross(flow, n)) * (s.b - .5) * .9);
	} else if (UV.x < 3.0) { // three strands laid over each other
		float u = fract(UV.x) * 6.2832;
		float v = UV.y;
		float a = fract(v + .16 * sin(u * 2.0));
		float b = fract(v + .5 - .16 * sin(u * 2.0));
		float side = step(0.0, sin(u * 2.0 + 1.57));
		float f = mix(a, b, side);
		light = .30 + 1.05 * sin(3.1416 * f) + .10 * sin((u * 6.0 + v * 60.0));
	} else if (UV.x > 3.99) { // tight curls: small coils over each other
		vec2 q = vec2((UV.x - 4.0) * 46.0, UV.y * 17.0);
		vec2 cell = floor(q + .5 * vec2(sin(q.y * 2.1), sin(q.x * 1.7)));
		vec2 at = fract(q + .5 * vec2(sin(q.y * 2.1), sin(q.x * 1.7))) - .5;
		float h = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
		float coil = sin(length(at) * 22.0 + atan(at.y, at.x) + h * 6.28);
		light = (.62 + .34 * coil) * mix(1.15, .55, smoothstep(.2, .6, length(at)));
	} else { // locs: matted rings along a rope
		float v = UV.y * 2.2 + lock_ * 9.0;
		light = .62 + .28 * sin(v * 6.2832 + sin(fract(UV.x) * 12.566) * 1.3) + .14 * sin(v * 21.0 + fract(UV.x) * 31.4);
	}
	if (!FRONT_FACING) n = -n;
	NORMAL = n;
	// Roots and inner hair are darker, ends a little lighter; every lock differs.
	float shade = mix(.62, 1.10, smoothstep(0.0, .45, along)) * (.86 + .28 * lock_);
	vec3 c = tint * light * shade;
	c = mix(c, c * vec3(1.10, .98, .88), (lock_ - .5) * .5);
	c = clamp(c, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? c : to_linear(c);
	ROUGHNESS = .55;
	SPECULAR = 0.0;
	AO = mix(.55, 1.0, smoothstep(0.0, .35, along));
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * .72 + .28, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
	// The band of light runs across the hairs, not across the surface.
	float s = dot(normalize(flow + NORMAL * .18), normalize(LIGHT + VIEW));
	float band = pow(max(0.0, 1.0 - s * s), 42.0) * smoothstep(-.1, .4, dot(NORMAL, LIGHT));
	SPECULAR_LIGHT += band * ATTENUATION * LIGHT_COLOR * (.10 + .55 * ALBEDO);
}

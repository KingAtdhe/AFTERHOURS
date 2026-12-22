shader_type spatial;
// One eye. UV is the direction seen from the middle of the ball, UV2.x how far
// towards the lids a point lies, UV2.y the radius of the iris on this ball.
uniform vec3 iris = vec3(.36, .22, .12);
uniform vec3 inner = vec3(.55, .36, .18);
uniform vec2 gaze = vec2(0.0);

vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); }
float hash(float n) { return fract(sin(n) * 43758.5453); }
float ring(float a) { float i = floor(a), f = fract(a); f = f * f * (3.0 - 2.0 * f); return mix(hash(i), hash(mod(i + 1.0, 64.0)), f); }

void fragment() {
	vec2 d = UV - gaze;
	float r = length(d) / UV2.y;
	float a = (atan(d.y, d.x) / 6.28318 + .5) * 64.0;
	float strands = ring(a) * .6 + ring(mod(a * 2.0, 64.0)) * .4;
	vec3 white = mix(vec3(.90, .885, .87), vec3(.80, .66, .62), smoothstep(.55, 1.05, UV2.x) * .7);
	vec3 colour = mix(inner, iris, smoothstep(.38, .72, r + strands * .22)) * (.72 + .5 * strands);
	colour *= 1.0 - .55 * smoothstep(.80, 1.0, r);
	float soft = max(fwidth(r), .01);
	vec3 c = mix(colour, white, smoothstep(1.0 - soft, 1.0 + soft + .05, r));
	c = mix(vec3(.02, .017, .016), c, smoothstep(.40 - soft, .40 + soft, r));
	// Shade of the upper lid and lashes, and the light in the eye.
	c *= mix(1.0, .42, smoothstep(.45, 1.05, UV2.x) * smoothstep(-.05, .22, UV.y)) * mix(1.0, .72, smoothstep(.75, 1.06, UV2.x));
	float spark = smoothstep(.11, .06, length(UV - vec2(-.13, .13))) + .35 * smoothstep(.07, .03, length(UV - vec2(.14, -.10)));
	c = mix(c, vec3(1.0), spark * .85 * smoothstep(1.02, .8, UV2.x));
	ALBEDO = OUTPUT_IS_SRGB ? c : to_linear(c);
	EMISSION = ALBEDO * spark * .4;
	ROUGHNESS = .12;
	SPECULAR = .5;
}

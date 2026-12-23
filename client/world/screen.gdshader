shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// The channels of a television: a slow picture, a fire, a reef, sound waves, off.
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform float shape = 1.78;
uniform int channel = 0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 fire(vec2 p, float t) {
	float n = noise(vec2(p.x * 5.0, p.y * 3.0 - t * 1.9)) * .6 + noise(vec2(p.x * 11.0, p.y * 6.0 - t * 3.1)) * .4;
	float heat = n * 1.25 + .62 - p.y * 1.75 - abs(p.x) * .55;
	vec3 glow = mix(vec3(.05, .015, .02), vec3(.95, .30, .05), smoothstep(.15, .6, heat));
	glow = mix(glow, vec3(1.0, .82, .38), smoothstep(.6, 1.05, heat));
	float logs = smoothstep(.13, .10, abs(p.y - .06 - .03 * sin(p.x * 5.0))) * step(abs(p.x), .62);
	return mix(glow, vec3(.16, .07, .04) + vec3(.5, .13, .02) * noise(p * 22.0 + t * .4), logs * .85);
}
vec3 reef(vec2 p, float t) {
	vec3 c = mix(vec3(.01, .12, .24), vec3(.06, .46, .58), p.y);
	c += .12 * smoothstep(.55, .9, noise(vec2(p.x * 3.0 + p.y * 1.4 - t * .12, t * .15))) * p.y;
	for (int k = 0; k < 7; k++) {
		float f = float(k), side = mod(f, 2.0) * 2.0 - 1.0, near = .55 + .11 * f;
		vec2 at = vec2((fract(t * (.025 + .012 * f) + f * .37) * 2.8 - 1.4) * side, .30 + .09 * f - .008 * f * f + .02 * sin(t * 1.3 + f * 2.0));
		vec2 q = (p - at) / (.085 * near); q.x *= side;
		float body = length(q * vec2(.72, 1.5)) - .62;
		float tail = max(abs(q.y) - (-q.x - .72) * .9, max(-q.x - 1.25, q.x + .72));
		vec3 hue = k % 3 == 0 ? vec3(1.0, .55, .16) : k % 3 == 1 ? vec3(1.0, .86, .34) : vec3(.55, .62, 1.0);
		hue *= .85 + .3 * step(.0, sin(q.x * 7.0));
		c = mix(c, hue, smoothstep(.10, .0, min(body, tail)));
		c = mix(c, vec3(.02), smoothstep(.12, .06, length(q - vec2(.42, .12))));
	}
	float hill = .12 + .10 * noise(vec2(p.x * 4.0, 2.0)) + .05 * noise(vec2(p.x * 17.0, 9.0));
	c = mix(c, mix(vec3(.40, .13, .30), vec3(.90, .42, .38), noise(p * 24.0)), smoothstep(.01, .0, p.y - hill));
	return c;
}
vec3 waves(vec2 p, float t) {
	vec3 c = mix(vec3(.05, .03, .12), vec3(.12, .05, .22), p.y);
	float column = floor((p.x + shape * .5) * 14.0), inner = abs(fract((p.x + shape * .5) * 14.0) - .5);
	float high = .08 + .55 * noise(vec2(column * .6, t * 1.7)) * (.6 + .4 * noise(vec2(column * 2.1, t * 3.0)));
	float bar = step(inner, .36) * step(abs(p.y - .5), high * .62) * step(.25, fract(p.y * 26.0));
	return mix(c, mix(vec3(.20, .92, .86), vec3(1.0, .32, .62), smoothstep(.0, .45, abs(p.y - .5))), bar);
}
void fragment() {
	vec2 p = vec2((UV.x - .5) * shape, 1.0 - UV.y);
	vec3 c;
	if (channel == 0) {
		float slow = TIME * .05;
		vec2 w = vec2(.86, .86 / shape * .62);
		c = texture(picture, vec2(.07, .14) + vec2(.07 * sin(slow), .05 * cos(slow * 1.3)) + UV * w).rgb * vec3(.86, .86, .9);
	} else if (channel == 1) c = fire(p, TIME);
	else if (channel == 2) c = reef(p, TIME);
	else if (channel == 3) c = waves(p, TIME);
	else c = vec3(.008, .009, .012) + .02 * smoothstep(.6, .0, length(UV - vec2(.2, .15)));
	ALBEDO = channel == 0 || channel == 4 ? c : pow(c, vec3(1.6));
}

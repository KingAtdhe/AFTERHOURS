shader_type spatial;
// One ground for a whole place: a base surface, and up to three others painted over it
// with a mask picture (red, green, blue). The edges are broken up by the surfaces
// themselves, so that a trodden path does not end in a ruled line.
uniform sampler2D base : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D base_relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D first : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D second : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D mask : repeat_disable, filter_linear;
uniform vec4 area = vec4(-30.0, -30.0, 60.0, 60.0); // x0, z0, width, depth of the mask
uniform float base_metres = 3.0;
uniform float first_metres = 3.0;
uniform float second_metres = 3.0;
uniform vec3 base_tint : source_color = vec3(1.0);
uniform vec3 first_tint : source_color = vec3(1.0);
uniform vec3 second_tint : source_color = vec3(1.0);
uniform vec3 third_tint : source_color = vec3(0.5); // the base surface, tinted (trodden, shaded)
uniform float sparkle = 0.0;
uniform float rough = 0.95;
uniform float worn = 0.0;       // the base lies on the paths in patches (snow, leaves)
varying vec3 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = world.xz;
	vec3 ground = texture(base, p / base_metres).rgb;
	float wide = texture(base, p / (base_metres * 5.3)).g;
	vec3 marks = texture(mask, (p - area.xy) / area.zw).rgb;
	vec2 inside = step(area.xy, p) * step(p, area.xy + area.zw);
	marks *= inside.x * inside.y;
	float drifts = noise(p * 0.55) * 0.6 + noise(p * 1.7 + 4.0) * 0.4;
	marks.r *= 1.0 - worn * smoothstep(0.42, 0.72, drifts);
	float ragged = (dot(ground, vec3(0.333)) - 0.5) * 0.35 + (wide - 0.5) * 0.4;
	vec3 share = smoothstep(vec3(0.30), vec3(0.70), marks + ragged * step(0.02, marks) * (1.0 - step(0.98, marks)));
	vec3 col = ground * base_tint * (0.86 + 0.28 * wide);
	col = mix(col, ground * third_tint, share.b);
	col = mix(col, texture(first, p / first_metres).rgb * first_tint, share.r);
	col = mix(col, texture(second, p / second_metres).rgb * second_tint, share.g);
	vec2 bump = (texture(base_relief, p / base_metres).xy * 2.0 - 1.0) * (1.0 - 0.6 * max(share.r, share.g));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	NORMAL = normalize((VIEW_MATRIX * vec4(n + vec3(bump.x, 0.0, -bump.y) * 1.5, 0.0)).xyz);
	// Fresh snow glitters where a crystal happens to face the eye.
	vec2 cell = floor(p * 26.0);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	float spark = step(0.9965, hash(cell + floor(eye.xz * 14.0))) * sparkle * (1.0 - max(share.r, share.g)) * (1.0 - smoothstep(4.0, 14.0, distance(CAMERA_POSITION_WORLD, world)));
	ALBEDO = col;
	EMISSION = vec3(spark);
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}

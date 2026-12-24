shader_type spatial;
// Walls, floors and ceilings of a home: surface.gdshader of the city, and paint that
// covers the colour of the material but not its joints and grain.
uniform sampler2D surface : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec2 metres = vec2(2.0);
uniform vec2 shift = vec2(0.0);
uniform float rough = 0.85;
uniform float depth = 0.8;
uniform vec4 paint = vec4(1.0); // sRGB
uniform float cover = 0.0;      // 1: only light and shade of the material are left
uniform float usual = 0.7;      // mean lightness of the picture as shown
varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 a = abs(n);
	vec2 uv;
	vec3 across;
	vec3 down;
	if (a.y > a.x && a.y > a.z) {
		uv = world.xz; across = vec3(1.0, 0.0, 0.0); down = vec3(0.0, 0.0, 1.0);
	} else if (a.x > a.z) {
		uv = vec2(-world.z * sign(n.x), -world.y); across = vec3(0.0, 0.0, -sign(n.x)); down = vec3(0.0, -1.0, 0.0);
	} else {
		uv = vec2(world.x * sign(n.z), -world.y); across = vec3(sign(n.z), 0.0, 0.0); down = vec3(0.0, -1.0, 0.0);
	}
	uv = uv / metres + shift;
	vec3 col = texture(surface, uv).rgb;
	float light = dot(col, vec3(0.3, 0.55, 0.15));
	// surface.gdshader multiplies with the paint in linear light; covered, the paint itself shows.
	vec3 as_is = col * pow(paint.rgb, vec3(2.2));
	ALBEDO = mix(as_is, paint.rgb * mix(1.0, light / usual, 0.85), cover);
	vec2 bump = (texture(relief, uv).xy * 2.0 - 1.0) * depth;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + across * bump.x - down * bump.y, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}

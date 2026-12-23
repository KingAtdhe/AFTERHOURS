shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Eyelashes: UV.x along the lid, UV.y from the root to the tip.
float hash(float n) { return fract(sin(n * 91.7) * 4375.85); }
void fragment() {
	float x = UV.x * 24.0, i = floor(x), f = fract(x);
	float lean = (hash(i) - .5) * .5;
	float hair = abs(f - .5 - lean * UV.y) * 2.0;
	float tall = .62 + .38 * hash(i + 7.0);
	// A solid line at the lid that breaks up into single lashes.
	if (UV.y > .26 && (hair > .85 - .75 * UV.y / tall || UV.y > tall)) discard;
	ALBEDO = vec3(.012, .009, .008);
	ROUGHNESS = .8;
	SPECULAR = .1;
}

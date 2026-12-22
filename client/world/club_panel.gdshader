shader_type spatial;
render_mode unshaded, shadows_disabled;
// Light tiles that change on the beat (bars = 0) or a level meter (bars = 1).
uniform vec2 cells = vec2(6.0);
uniform float bars = 0.0;
uniform float now = 0.0; // beats of the club track

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
vec3 hue(float h) { return 0.5 + 0.5 * cos(6.2832 * (h + vec3(0.0, 0.33, 0.67))); }

void fragment() {
	float t = now;
	float step_ = floor(t);
	float kick = exp(-3.5 * fract(t));
	vec2 cell = floor(UV * cells);
	vec2 f = fract(UV * cells);
	vec2 e = smoothstep(vec2(0.03), vec2(0.09), f) * smoothstep(vec2(0.03), vec2(0.09), 1.0 - f);
	float gap = e.x * e.y;
	vec3 col;
	if (bars > 0.5) {
		float slow = hash(vec2(cell.x, step_));
		float last = hash(vec2(cell.x, step_ - 1.0));
		float middle = 1.0 - abs(cell.x / cells.x - 0.5) * 1.3;
		float level = mix(last, slow, smoothstep(0.0, 0.25, fract(t))) * middle * (0.55 + 0.45 * kick);
		float y = 1.0 - (cell.y + 0.5) / cells.y;
		vec3 ramp = mix(vec3(0.25, 0.85, 0.95), vec3(1.0, 0.25, 0.55), y);
		col = vec3(0.02, 0.015, 0.035) + ramp * step(y, level + 0.06) * 0.85;
	} else {
		// Four patterns, eight beats each.
		float pattern = mod(floor(step_ / 8.0), 4.0);
		vec2 c = cell - (cells - 1.0) * 0.5;
		float on;
		if (pattern < 1.0) on = mod(cell.x + cell.y + step_, 2.0);
		else if (pattern < 2.0) on = step(abs(max(abs(c.x), abs(c.y)) - mod(step_, 3.0) - 0.5), 0.1);
		else if (pattern < 3.0) on = step(0.55, hash(cell + step_));
		else on = step(mod(cell.x + step_, 3.0), 0.5);
		float mixer = 0.5 + 0.5 * sin(step_ * 0.39 + 0.45 * (cell.x + cell.y));
		vec3 tint = mix(vec3(1.0, 0.25, 0.55), mix(vec3(0.45, 0.35, 1.0), vec3(0.25, 0.9, 1.0), smoothstep(0.4, 1.0, mixer)), smoothstep(0.0, 0.6, mixer));
		col = tint * (0.20 + on * (0.42 + 0.55 * kick));
		col += tint * on * 0.25 * (1.0 - length(f - 0.5));
	}
	ALBEDO = pow(col * mix(0.12, 1.0, gap), vec3(1.6));
}

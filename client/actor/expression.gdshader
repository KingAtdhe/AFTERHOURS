shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float smile : hint_range(0.0, 1.0) = 0.0;

// Street 01 portrait coordinates in the original shared clothing atlas.
const vec2 SIZE_PX = vec2(1536.0, 857.0);

void vertex() {
    vec2 p = UV * SIZE_PX;
    vec2 corner = vec2(abs(p.x - 205.0) - 30.0, p.y - 417.0);
    float lift = smile * (1.0 - smoothstep(0.0, 1.0, length(corner / vec2(30.0, 24.0))));
    VERTEX.y += lift * 0.0040;
    VERTEX.x += sign(p.x - 205.0) * lift * 0.0016;
}

void fragment() {
    vec2 p = UV * SIZE_PX;
    vec3 base = texture(atlas, UV).rgb;
    float dx = abs(p.x - 206.0) - 42.0;
    float width = 1.0 - smoothstep(19.0, 29.0, abs(dx));
    float arc = max(0.0, 1.0 - dx * dx / 576.0);
    float center = 332.0 - 0.13 * dx;
    float top = center - 4.0 - 8.0 * arc;
    float seam = center + 4.0 * arc;
    float upper = mix(top, seam, blink);
    float lower = mix(center + 4.0 + 5.0 * arc, seam, blink);
    // Lay the upper lid over the iris. The lower lid rises slightly to meet it.
    float cover = max(1.0 - smoothstep(upper - 1.0, upper + 1.0, p.y),
                      smoothstep(lower - 1.0, lower + 1.0, p.y));
    float mask = width * smoothstep(0.0, 0.32, blink)
                 * (1.0 - smoothstep(11.0, 18.0, abs(p.y - center)));
    if (mask > 0.0) {
        float skin_y = p.y <= upper + 1.0 ? 315.0 : 347.0;
        vec3 lid = textureLod(atlas, vec2(p.x, skin_y) / SIZE_PX, 1.5).rgb;
        base = mix(base, lid, cover * mask);
        float lash = 1.0 - smoothstep(0.7, 2.2, abs(p.y - upper));
        base = mix(base, vec3(0.018, 0.008, 0.005), lash * mask);
    }
    ALBEDO = base;
    ROUGHNESS = 0.71;
}

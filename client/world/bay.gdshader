shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 world;

uniform vec3 solar = vec3(-.02,.128,-1.);
uniform float daylight = 0.;
uniform float night = 0.;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 d = normalize(world - CAMERA_POSITION_WORLD);
	float t = TIME * .9;
	vec2 p = world.xz;
	float ripple = sin(p.y*6. + t*1.1 + 1.4*sin(p.x*1.1+t));
	ripple += sin(p.y*16. - t + sin(p.x*1.7+t*.54));
	float horizon = pow(1.-abs(d.y),8.);
	float sun = pow(max(dot(normalize(d.xz), normalize(solar.xz)),0.),66.);
	vec3 col = mix(vec3(.016,.087,.145),vec3(.39,.15,.25),horizon);
	col = mix(col,mix(vec3(.04,.31,.43),vec3(.39,.73,.85),horizon),daylight);
	col = mix(col,mix(vec3(.02,.05,.13),vec3(.08,.14,.27),horizon),night);
	float moon = pow(max(dot(normalize(d.xz),-normalize(solar.xz)),0.),66.);
	col += night * vec3(.6,.81,1.) * smoothstep(.38,1.8,ripple) * horizon * moon;
	col += mix(vec3(1.,.34,.08),vec3(1.),daylight) * (1.-night) * (smoothstep(.38,1.8,ripple)+.12) * horizon * sun;
	col += vec3(.12,.22,.21) * (1.-.75*night) * smoothstep(1.3,1.9,ripple);
	ALBEDO = col;
}

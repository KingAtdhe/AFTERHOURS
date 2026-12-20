shader_type sky;
uniform vec3 solar = vec3(-.02,.128,-1.);
uniform float daylight = 0.;
uniform float night = 0.;

// The bottom of the solar disc dissolves into narrow bands over the bay.
void sky() {
	vec3 d = EYEDIR;
	vec3 color = mix(vec3(.94,.48,.35), vec3(.70,.29,.45), smoothstep(.0,.17,d.y));
	color = mix(color, vec3(.17,.18,.39), smoothstep(.09,.4,d.y));
	color = mix(color, vec3(.016,.029,.10), smoothstep(.32,.85,d.y));
	vec3 noon = mix(vec3(.88,.93,.95),vec3(.11,.45,.82),smoothstep(.0,.68,d.y));
	color = mix(color,noon,daylight);
	vec3 midnight = mix(vec3(.24,.17,.37),vec3(.025,.039,.14),smoothstep(.0,.36,d.y));
	vec3 cell = d*145.;
	vec3 seed = fract(floor(cell)*vec3(.1031,.1030,.0973));
	seed += dot(seed,seed.yzx+33.33);
	float star = fract((seed.x+seed.y)*seed.z);
	midnight += step(.967,star)*(1.-smoothstep(.07,.22,length(fract(cell)-.5)))*smoothstep(.06,.38,d.y);
	float moon = length(d+solar);
	midnight += vec3(.18,.24,.46)*exp(-moon*11.);
	midnight = mix(midnight,vec3(.82,.93,1.),1.-smoothstep(.037,.041,moon));
	color = mix(color,midnight,night);
	float r = length(d-solar);
	color += vec3(.67,.35,.14)*exp(-r*7.)*(1.-night);
	float stripes = smoothstep(.0,.11,d.y) + .5*sin(d.y*620.);
	color = mix(color, vec3(2.,1.4,.75), (1.-smoothstep(.056,.058,r))*smoothstep(-.03,.04,stripes));
	COLOR = color;
}

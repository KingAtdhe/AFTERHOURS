shader_type sky;
uniform vec3 solar = vec3(-.02,.128,-1.);
uniform float daylight = 0.;
uniform float night = 0.;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
float clouds(vec2 p) {
	return .52*noise(p)+.27*noise(p*2.1+3.7)+.14*noise(p*4.3+9.1)+.07*noise(p*8.9+1.3);
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y,0.);
	float toward = .5+.5*dot(normalize(d.xz+vec2(.0001)),normalize(solar.xz+vec2(.0001)));
	vec3 dusk = mix(vec3(.62,.30,.27),vec3(.93,.50,.25),toward);
	dusk = mix(dusk,vec3(.42,.27,.40),smoothstep(.02,.24,up));
	dusk = mix(dusk,vec3(.12,.17,.34),smoothstep(.16,.62,up));
	vec3 noon = mix(vec3(.66,.79,.88),vec3(.12,.34,.66),smoothstep(0.,.62,up));
	vec3 dark = mix(vec3(.075,.075,.14),vec3(.012,.018,.055),smoothstep(0.,.45,up));
	vec3 color = mix(mix(dusk,noon,daylight),dark,night);
	vec3 cell = d*145.;
	vec3 seed = fract(floor(cell)*vec3(.1031,.1030,.0973));
	seed += dot(seed,seed.yzx+33.33);
	float star = fract((seed.x+seed.y)*seed.z);
	color += night*.8*step(.972,star)*(1.-smoothstep(.05,.2,length(fract(cell)-.5)))*smoothstep(.06,.38,up);
	float r = length(d-solar);
	vec3 warm = mix(vec3(1.,.55,.25),vec3(1.,.95,.85),daylight);
	color += warm*(.55*exp(-r*5.)+.5*exp(-r*22.))*(1.-night);
	color = mix(color,warm*1.6,(1.-smoothstep(.030,.040,r))*(1.-night)*smoothstep(-.02,.02,d.y));
	float moon = length(d+solar);
	color += night*vec3(.12,.16,.28)*exp(-moon*10.);
	color = mix(color,vec3(.86,.91,1.),night*(1.-smoothstep(.026,.030,moon)));
	vec2 plane = d.xz/(up+.12);
	float cover = smoothstep(.50,.78,clouds(plane*1.15+vec2(3.1,7.4)))*smoothstep(.015,.16,up);
	vec3 lit = mix(mix(vec3(.52,.33,.40),vec3(1.,.62,.42),toward),vec3(1.,1.,1.),daylight);
	lit = mix(lit,vec3(.07,.08,.14),night);
	color = mix(color,lit,cover*.72);
	COLOR = color;
}

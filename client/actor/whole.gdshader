shader_type spatial;
// People made in one piece. The body is an ordinary textured surface. On the face the
// colour is looked up in a front picture (tools/whole_faces.py) a little beside the place
// it is at: lids come down over the eyes, lips part, corners and brows move.
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D front : source_color, filter_linear_mipmap, repeat_disable;
uniform float moves = 0.0; // 0 at rest and far away: then the face costs nothing
uniform vec4 lids = vec4(0.0); // right and left eye closed, squint, brows up
uniform vec4 lips = vec4(0.0); // open, corners up, narrow; how far brows draw together
uniform vec2 gaze = vec2(0.0);
uniform vec3 jaw = vec3(0.0); // where the chin goes, in the space of the mesh
// For each eye: middle, half width, skin above and below that moves; the line of the
// lashes above and below; brow. Then the mouth: middle, half width, chin, nose; the
// lines of both lips; closed lips in the picture, lower edge, gap, how far it may open.
uniform vec4 shape[12];
// Colours of one's own (whole.gd paint()). regions says what each place is: a corner of
// the colour cube for skin, hair, top, bottom, shoes, second top; the last one, glasses
// and jewellery, is never changed. turn holds for each of them how a colour becomes the
// new one: three rows, red green blue and a constant, on colours as the screen has them.
uniform float coloured = 0.0;
uniform sampler2D regions : filter_linear_mipmap, repeat_enable;
uniform vec4 turn[18];
// In the front picture: lips, irises, brows; below them lids, cheeks and what is no skin.
uniform float painted = 0.0;
uniform sampler2D paints : filter_linear_mipmap, repeat_disable;
uniform vec4 lipstick = vec4(0.0);  // colour and strength
uniform vec4 iris = vec4(0.0);
uniform vec4 brow = vec4(0.0);
uniform vec4 shadow = vec4(0.0);
uniform vec4 blush = vec4(0.0);
uniform vec2 usual = vec2(.4);      // how bright lips and irises are in the picture
// The neck of a head on another body (whole_mix.gd): both sides come to one colour.
uniform float mended = 0.0;
uniform vec3 throat = vec3(.6,.45,.36); // round the line both sides are simply this colour
uniform int piece = 0;               // 1: only the head, 2: only the clothes and the body, 3: only trousers, legs and shoes
uniform float legless = 0.0;         // the clothes without them
uniform float lent = 0.0;            // clothes that lay under long hair: gaps take the colour round about
uniform int rest = 5;
// Cloth that nobody could see under the hair is black in the picture and counts as a gap.
uniform vec4 strands = vec4(0.0);     // their colour, if single strands were taken for cloth
varying vec4 mend;
varying vec4 below;
varying vec4 place;

void vertex() {
	place = vec4(UV2, COLOR.r, COLOR.b);
	mend = CUSTOM0;
	below = CUSTOM1;
	VERTEX += jaw*COLOR.g;
}

float line(vec4 c, float t) {
	t = clamp(t,-1.0,1.0);
	return c.x+t*(c.y+t*(c.z+t*c.w));
}

float bell(float x) {
	x = clamp(1.0-x*x,0.0,1.0);
	return x*x;
}

float bright(vec3 v) {
	return dot(v,vec3(.30,.59,.11));
}

// The regions are read finer than the distance asks for: coarse levels would mix pieces
// that only lie side by side in the picture.
// The new colour of a place of the body. bare: eyes and teeth keep theirs.
vec3 recolour(vec3 v, vec2 at, float bare) {
	vec3 k = smoothstep(.22,.78,texture(regions,at,-2.0).rgb);
	vec3 o = 1.0-k;
	float part[7];
	part[0] = o.r*o.g*o.b*(1.0-bare);
	part[1] = k.r*o.g*o.b;
	part[2] = o.r*k.g*o.b;
	part[3] = o.r*o.g*k.b;
	part[4] = o.r*k.g*k.b;
	part[5] = k.r*k.g*o.b;
	part[6] = 1.0-part[0]-part[1]-part[2]-part[3]-part[4]-part[5];
	vec4 a = vec4(part[6],0.0,0.0,0.0);
	vec4 b = a.yxyy;
	vec4 c = a.yyxy;
	for (int i = 0; i < 6; i++) {
		a += turn[i*3]*part[i];
		b += turn[i*3+1]*part[i];
		c += turn[i*3+2]*part[i];
	}
	vec4 w = vec4(v,1.0);
	return max(vec3(dot(a,w),dot(b,w),dot(c,w)),vec3(.03));
}

// One eye. Returns where to look; shut is 1 on the lid that has come down.
vec2 eye(int i, vec2 p, float closed, float squint, inout float shut, inout float wet) {
	vec4 a = shape[i];
	float t = (p.x-a.x)/a.y;
	if (abs(t) > 1.0 || p.y < shape[i+3].y-.1 || p.y > shape[i+3].y+.4)
		return p;
	float up = line(shape[i+1],t);
	float low = max(line(shape[i+2],t),up);
	float ends = 1.0-smoothstep(.92,1.0,abs(t));
	// The lower lid rises a little to meet the upper one.
	float rise = (low-up)*max(squint*.38,closed*.14)*ends;
	float from = low-rise;
	float edge = mix(up,from+.011,closed*ends);
	float top = up-abs(a.z);
	float under = low+a.w;
	if (p.y > top && p.y < edge) {
		shut = smoothstep(up-.01,up+.01,p.y)*closed;
		wet = -closed*ends*smoothstep(.018,.002,edge-p.y);
		if (a.z < 0.0) { // glasses begin right above the lashes: skin from below the eye
			wet = min(wet,-.45*closed*ends);
			return p.y < up ? p : vec2(p.x,low+.022+(edge-p.y)*.6);
		}
		return vec2(p.x,top+(p.y-top)*(up-top)/max(edge-top,.0001));
	}
	if (p.y >= from && p.y < under)
		return vec2(p.x,under-(under-p.y)*(under-low)/max(under-from,.0001));
	if (p.y > up && p.y < low) {
		float h = clamp((p.y-up)/max(low-up,.001),0.0,1.0);
		return p-gaze*vec2(bell(t),h*(1.0-h)*4.0*ends)*vec2(a.y*.30,(low-up)*.22);
	}
	return p;
}

void fragment() {
	vec4 skin = texture(albedo,UV);
	vec3 colour = skin.rgb;
	bool gap = false;
	if (piece == 0 && legless > .5) {
		vec3 k = smoothstep(.3,.7,texture(regions,UV,-2.0).rgb);
		if (k.b*(1.0-k.r)+((1.0-k.r)*(1.0-k.g)*(1.0-k.b)+k.r*(1.0-k.g)*k.b)*step(.5,mend.a) > .5)
			discard;
	}
	if (piece > 0) { // hair belongs to the head, cloth to the body, skin to whose side of the line it is
		vec3 k = smoothstep(.3,.7,texture(regions,UV,-2.0).rgb);
		float hair = k.r*(1.0-k.g)*(1.0-k.b);
		float bare = (1.0-k.r)*(1.0-k.g)*(1.0-k.b)+k.r*(1.0-k.g)*k.b;
		float cloth = 1.0-hair-bare;
		if (piece == 1 && mend.a < .92) { // near a collar the skin already has the collar's colour
			for (int i = 0; i < 4; i++) {
				vec3 b = texture(regions,UV+vec2(i < 2 ? 1.8 : -1.8,i%2 == 0 ? 1.8 : -1.8)/1024.0,-2.0).rgb;
				bare *= 1.0-smoothstep(.35,.65,max(b.g,b.b*(1.0-b.r)));
			}
		}
		float side = mend.a > .5 ? 1.0 : 0.0;
		if (lent > 0.0 && below.a > .75)
			gap = true;
		else if (lent > 0.0 && below.a > .4 && side < .5 && cloth > .5)
			gap = bright(colour) < .32*bright(below.rgb) || (strands.a > 0.0 && distance(colour,strands.rgb) < distance(colour,below.rgb));
		float legs = k.b*(1.0-k.r); // trousers and shoes
		if (piece == 3) {
			if (!gap && legs+bare*step(.5,place.z) < .5)
				discard;
			bare = 0.0;
			side = 0.0;
			cloth = 1.0;
		} else if (legless > .5 && !gap && legs+bare*step(.5,place.z) > .5)
			discard;
		if (!gap && (piece == 1 ? hair+bare*side : cloth+bare*(1.0-side)) < .5)
			discard;
	}
	float bumps = 1.0-.85*place.w;
	float gloss = .35;
	float rough = .72;
	if (place.w > 0.0) // a flaw of the model is painted over in the front picture
		colour = mix(colour,texture(front,place.xy).rgb,smoothstep(.0,.8,place.w));
	vec2 q = place.xy;
	float hole = 0.0;
	if (moves > 0.0 && place.z > .5) {
		vec2 p = place.xy;
		float shut = 0.0;
		float wet = 0.0;
		// Brows, and with them the forehead just above.
		for (int k = 0; k < 2; k++) {
			vec4 b = shape[k*4+3];
			float over = bell((q.x-b.x)/(shape[k*4].y*1.7))*bell((q.y-b.y)/(b.z*1.25));
			q.y += over*lids.w*b.z*.42;
		}
		q = eye(0,q,lids.x,lids.z,shut,wet);
		q = eye(4,q,lids.y,lids.z,shut,wet);
		vec4 m = shape[8];
		vec4 more = shape[11];
		// Corners of the mouth.
		for (int side = -1; side < 2; side += 2) {
			float s = float(side);
			vec2 corner = vec2(m.x+s*m.y,line(shape[9],s));
			float near = bell(length((q-corner)*vec2(1.0,1.15))/(m.y*1.05));
			q -= near*m.y*(lips.y*vec2(s*.13,-.17)-lips.z*vec2(s*.24,0.0));
		}
		float t = (q.x-m.x)/m.y;
		if (q.y > m.w && q.y < m.z && abs(t) < 1.6) {
			float up = line(shape[9],t);
			float low = max(line(shape[10],t),up);
			float wide = bell(t*.99)*(1.0-.25*bell(t))+.0;
			float skirt = bell(t/1.6); // the cheeks beside the mouth go along
			float down = lips.x*more.w*m.y*.62;
			float lift = down*.20*wide;
			float drop = down*wide;
			float base = m.z;
			if (q.y > up-lift && q.y < low+drop && abs(t) < 1.0) {
				if (q.y < up || q.y > low || more.x > .5)
					hole = 1.0;
			}
			if (hole > 0.0) {
				float h = clamp((q.y-(up-lift))/max(low+drop-up+lift,.0001),0.0,1.0);
				vec3 inside = mix(vec3(.105,.022,.020),vec3(.23,.060,.055),smoothstep(.55,1.0,h));
				float size = m.y*.23; // the teeth hang from the upper lip
				float teeth = more.x*(1.0-smoothstep(size*.8,size,q.y-(up-lift)))*smoothstep(.0,.004,q.y-(up-lift))*(1.0-smoothstep(.45,.80,abs(t)));
				inside = mix(inside,vec3(.70,.62,.55)*(1.0-.55*t*t),teeth);
				float above = more.x > .5 ? q.y-(up-lift) : q.y < up ? up-q.y : q.y-low;
				float soft = smoothstep(0.0,.007,min(above,low+drop-q.y));
				vec2 lip = vec2(q.x,low+drop-q.y < above ? low : more.x > .5 ? up : q.y < up ? up : low);
				colour = mix(texture(front,lip).rgb*.7,inside,soft);
			} else if (q.y <= up) {
				float reach = max(up-m.w,.001);
				q.y = m.w+(q.y-m.w)*reach/max(reach-lift*(1.0-0.0),.001);
			} else if (q.y >= low) {
				float reach = max(base-low,.001);
				float d = down*max(wide,skirt*.35);
				d = min(d,reach*.8);
				q.y = q.y < low+d ? low : base-(base-q.y)*reach/max(reach-d,.001);
			}
		}
		if (hole > 0.0) {
			bumps = 0.0;
			gloss = .15;
		} else {
			// Where nothing moves the finer picture of the body stays.
			float moved = clamp(length(q-p)*160.0,0.0,1.0)*smoothstep(.5,.6,place.z);
			colour = mix(colour,texture(front,q).rgb,moved);
			colour *= 1.0-.55*max(-wet,0.0); // the lashes of a closed eye
			bumps *= 1.0-.75*shut;
		}
	}
	if (gap) {
		vec4 v = vec4(below.rgb,1.0);
		vec3 a = vec3(dot(turn[0],v),dot(turn[1],v),dot(turn[2],v));
		vec3 b = vec3(dot(turn[6],v),dot(turn[7],v),dot(turn[8],v));
		vec3 c = vec3(dot(turn[rest*3],v),dot(turn[rest*3+1],v),dot(turn[rest*3+2],v));
		float s = place.x;
		float t = min(place.y,1.0-s);
		colour = max(a*s+b*t+c*(1.0-s-t),vec3(.03));
		bumps = 0.0;
	} else if (coloured > 0.0 && hole < .5) {
		vec3 v = colour;
		vec3 upper = vec3(0.0);
		vec3 lower = vec3(0.0);
		if (painted > 0.0 && place.z > .5 && clamp(q,vec2(.004),vec2(.996)) == q) {
			float on = smoothstep(.5,.8,place.z);
			upper = texture(paints,vec2(q.x,q.y*.5)).rgb*on;
			lower = texture(paints,vec2(q.x,q.y*.5+.5)).rgb*on;
		}
		vec3 new = recolour(v,UV,lower.b);
		float light = bright(v);
		new = mix(new,iris.rgb*clamp(light/usual.y,.15,2.2),upper.g*iris.a);
		new = mix(new,brow.rgb*(.55+.9*light),upper.b*brow.a);
		new = mix(new,shadow.rgb*(.45+.8*light),lower.r*shadow.a);
		new = mix(new,blush.rgb*(.35+1.0*bright(new)),lower.g*blush.a);
		new = mix(new,lipstick.rgb*clamp(.35+.65*light/usual.x,.3,1.7),upper.r*lipstick.a);
		gloss = mix(gloss,.6,upper.r*lipstick.a);
		colour = new;
	}
	float plain = 0.0;
	if (mended > 0.0) {
		vec3 k = texture(regions,UV,-2.0).rgb;
		float bare = gap ? 0.0 : 1.0-smoothstep(.2,.6,max(k.r*(1.0-k.b),max(k.g,max(k.b*(1.0-k.r),k.r*k.b)))); // jewellery and braces keep their colour
		colour *= mix(vec3(1.0),mend.rgb*2.0,bare);
		float away = (mend.a-.5)*.125;
		plain = bare*(piece == 1 ? 1.0-smoothstep(.007,.024,away) : 1.0-smoothstep(.006,.048,-away));
		plain *= 1.0-smoothstep(0.0,.4,place.z)*step(.5,moves);
		colour = mix(colour,throat,plain);
		bumps *= 1.0-plain;
	}
#ifdef OPEN
	if (!FRONT_FACING)
		colour *= gap ? 1.0 : mix(.42,1.0,plain);
#endif
	if (gap && !FRONT_FACING)
		NORMAL = -NORMAL;
	ALBEDO = colour*.848; // white cloth keeps its folds in the sun
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = bumps;
	ROUGHNESS = rough;
	SPECULAR = gloss;
	// As on the painted faces: a little light of its own keeps people readable at night.
	EMISSION = colour*vec3(.0245,.0196,.0163);
}

shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=pos.xz;
	float t=TIME;
	float f=sin(p.x*.8+t*.6)+sin(p.x*3.1-p.y*.6+t);
	float r=sin(p.y*8.+f+t)+sin(p.y*13.+f*2.-t*.8);
	float dist=distance(CAMERA_POSITION_WORLD,pos);
	vec3 col=mix(vec3(.12,.82,.83),vec3(.025,.39,.62),smoothstep(6.,48.,dist+f*2.+r));
	col+=vec3(.36,.34,.23)*smoothstep(1.3,1.98,r);
	float edge=p.y+13.8+f*.08+sin(t)*.12;
	col=mix(col,vec3(.86,1.,.97),smoothstep(-.4,.15,edge+r*.09));
	col=mix(col,vec3(.47,.80,.88),smoothstep(48.,156.,dist));
	ALBEDO=col;
}

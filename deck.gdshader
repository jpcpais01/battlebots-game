shader_type spatial;
render_mode unshaded;
uniform bool arena;
uniform vec3 accent:source_color;
uniform vec4 shadow_a;
uniform vec4 shadow_b;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float capsule(vec2 p,vec2 a,vec2 b,float radius) {
	vec2 line=b-a;
	float u=clamp(dot(p-a,line)/max(.0001,dot(line,line)),0.,1.);
	return 1.-smoothstep(radius*.4,radius*1.5,length(p-a-line*u));
}
float shadow(vec2 p,vec4 s){
	vec2 offset=p-s.xy;
	return .41*capsule(offset,vec2(0),s.zw+vec2(.55,-.33),.34)+.18*capsule(offset,vec2(0),s.zw+vec2(-.59,.41),.47);
}
void fragment(){
	vec2 p=wp.xz;
	float d=length(p);
	float grain=fract(52.982*fract(dot(floor(p*360.),vec2(.06711,.005837))));
	float a=abs(p.x)+grain*.033;
	float ray=exp(-abs(a-1.75)*4.)+.24*exp(-abs(a-2.8)*4.);
	vec3 hangar=vec3(.044,.075,.113)+vec3(.15,.26,.34)*(ray+.72*exp(-d*d*.49));
	hangar*=.72+.35*grain;
	if(d>1.6)hangar+=vec3(.21,.045,.0)*exp(-abs(a-2.74)*5.);
	if(d<1.38)hangar+=vec3(.06,.069,.086);
	vec2 edge=abs(p);
	float oct=max(max(edge.x,edge.y),.70710678*(edge.x+edge.y));
	float mat=dot(vec2(sin(29.*p.x),cos(31.*p.y)),vec2(.009));
	vec3 canvas=mix(vec3(.48,.53,.58),vec3(.073,.113,.171),smoothstep(.15,5.1,oct))*(.912+.11*grain+mat);
	float sweep=.5+.5*cos(p.x*1.23+p.y*.63+TIME*.48);
	canvas+=accent*(.065+.25*sweep)*smoothstep(1.7,4.6,d);
	float seams=step(.987,max(fract(p.x*.67),fract(p.y*.67)));
	canvas*=1.-.068*seams;
	canvas+=.106*exp(-abs(oct-3.59)*64.);
	canvas*=1.-.32*smoothstep(3.92,4.12,oct);
	canvas+=accent*.54*exp(-abs(oct-4.22)*125.);
	canvas*=1.-min(.73,shadow(p,shadow_a)+shadow(p,shadow_b));
	ALBEDO=arena?canvas:hangar;
}

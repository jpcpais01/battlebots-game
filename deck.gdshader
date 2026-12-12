shader_type spatial;
render_mode unshaded;
uniform bool arena;
uniform vec3 accent:source_color;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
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
	vec3 canvas=mix(vec3(.37,.45,.54),vec3(.08,.116,.174),smoothstep(.0,5.4,d))*(.91+.1*grain);
	float spot=max(0.,dot(normalize(vec2(.73,.65)),normalize(p+.0001)));
	canvas+=accent*(.065+.18*pow(spot,5.))*smoothstep(1.7,4.6,d);
	ALBEDO=arena?canvas:hangar;
}

shader_type spatial;
render_mode unshaded;
uniform bool arena;
uniform vec3 accent:source_color;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}

float pool(vec2 p,float width){
	return 1./(1.+width*dot(p,p));
}

void fragment(){
	vec2 p=wp.xz;
	float d=length(p);
	float grain=fract(52.982*fract(dot(floor(p*360.),vec2(.06711,.005837))));
	vec3 view=normalize(CAMERA_POSITION_WORLD-wp);
	vec3 r=vec3(-view.x,view.y,-view.z);
	float gloss=(1.-view.y)*(1.-view.y);
	vec3 surface;
	if(!arena){
		// Project the circular work light and flanking strip lights onto
		// the brushed metal. View-dependent stretch increases at grazing angles.
		vec3 q=wp+r*(2.36+wp.z)/max(.06,-r.z);
		float ring=length(q.xy-vec2(0.,1.61))-2.22;
		float beam=abs(abs(q.x)-1.77);
		float smear=(grain-.5)*.064;
		float glint=pool(vec2(ring+smear,0.),37.)*.51+pool(vec2(beam+smear,0.),16.)*.48;
		vec3 floor_light=vec3(.39,.73,1.)*glint*gloss;
		surface=vec3(.036,.054,.084)+floor_light+vec3(.075,.118,.159)*pool(p,1.3);
		if(d<1.38){
			surface+=vec3(.026,.039,.049);
			surface*=.94+.043*cos(d*270.);
		}
		surface+=vec3(.94,.26,.06)*pool(vec2(abs(q.x)-2.51,0.),9.)*gloss*.43;
		surface*=.79+.31*grain;
	}else{
		vec2 edge=abs(p);
		float oct=max(max(edge.x,edge.y),.70710678*(edge.x+edge.y));
		float mat=dot(vec2(sin(29.*p.x),cos(31.*p.y)),vec2(.007));
		surface=mix(vec3(.39,.44,.49),vec3(.051,.092,.146),smoothstep(.15,4.86,oct))*(.924+.085*grain+mat);
		float sweep=.5+.5*cos(p.x*1.23+p.y*.63+TIME*.48);
		surface+=accent*(.065+.21*sweep)*smoothstep(1.7,4.6,d);
		float seams=step(.987,max(fract(p.x*.67),fract(p.y*.67)));
		surface*=1.-.048*seams;
		surface+=.106*exp(-abs(oct-3.59)*64.);
		surface*=1.-.32*smoothstep(3.92,4.12,oct);
		surface+=accent*.54*exp(-abs(oct-4.22)*125.);
		// Wide overhead key and a broken reflection of the LED cage rail.
		vec2 lamp=p+r.xz*4.4/max(.21,r.y);
		float bank=abs(length(lamp)-5.8);
		surface+=vec3(.64,.84,1.)*(.069+.082*grain)*pool(vec2(bank,0.),.57);
		surface+=vec3(.055,.058,.062)*pool(p-vec2(-1.,.8),.74);
		float rim=abs(max(abs(r.x),abs(r.z))-.91);
		surface+=accent*gloss*.186*pool(vec2(rim,0.),113.)*(.43+.75*grain);
	}
	ALBEDO=surface;
}

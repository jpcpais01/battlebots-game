shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D tide : filter_linear_mipmap,repeat_enable;
global uniform bool economy;
uniform float chair_scale=1.;
varying vec3 ray;
void vertex(){
	ray=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
float soft_box(vec2 p,vec2 size,float blur){
	return 1.-smoothstep(-blur,blur,length(max(abs(p)-size,0.))-.08);
}
void fragment(){
	vec3 dir=normalize(ray);
	float t=TIME;
	vec3 rgb;
	if(dir.y>-.005){
		float h=max(0.,dir.y);
		vec2 sky=dir.xz/(h+.08)*.053;
		vec3 noise=texture(tide,sky+vec2(.002*t,0.)).rgb;
		float clouds=noise.r*.7+noise.g*.25+.15*texture(tide,sky*3.).r;
		rgb=mix(vec3(.92,.98,1.),vec3(.05,.52,.86),smoothstep(-.065,.43,pow(h,.69)));
		rgb=mix(rgb,mix(vec3(.8,.9,.98),vec3(1.,.99,.93),smoothstep(.59,.79,clouds)),smoothstep(.535,.65,clouds)*smoothstep(.005,.09,h));
		rgb+=vec3(.48,.27,.11)*pow(max(0.,dot(dir,normalize(vec3(-.6,.28,-1.)))),15.);
	}else{
		vec2 p=CAMERA_POSITION_WORLD.xz-dir.xz*CAMERA_POSITION_WORLD.y/dir.y;
		float edge=-p.y+p.x*.18-3.1+.36*sin(p.x*1.1);
		vec3 stone=texture(tide,p*.21).rgb;
		float line=edge+.34*sin(t*1.65+p.x*.53)+.43*(stone.r-.5);
		vec3 sand=vec3(1.,.865,.695)*(.91+.134*stone.r+.12*(stone.g-.5)+.19*(stone.b-.5));
		sand*=1.-.29*smoothstep(-1.,-.28,edge);
		if(line<.12){
			// Shadow of the recliner, table and feet in chair coordinates.
			vec2 q=mat2(vec2(.5817,-.8134),vec2(.8134,.5817))*p/chair_scale;
			float shade=soft_box(q-vec2(.21,.02),vec2(.47,1.31),.14);
			shade=max(shade,1.-smoothstep(.32,.43,length(q-vec2(1.12,-.06))));
			shade+=.38*soft_box(q-vec2(0.,.05),vec2(.36,1.18),.35);
			vec2 foot=vec2(abs(q.x)-.51,abs(q.y-.345)-.605);
			shade+=.86*(1.-smoothstep(.025,.146,length(foot)));
			shade+=.36*(1.-smoothstep(.11,.35,length(q-vec2(.977,.055))));
			float dapple=smoothstep(.35,.52,stone.r+.12*stone.g)*smoothstep(.85,2.55,abs(p.x+p.y*.46));
			sand*=mix(vec3(1.),vec3(.48,.60,.77),clamp(.65*dapple+shade*.81,0.,1.22));
		}
		if(line>-.18){
			vec2 uv=p*vec2(.11,.38);
			vec3 wave=texture(tide,uv+vec2(.017,-.048)*t).rgb;
			vec3 curl=texture(tide,uv*vec2(1.8,1.25)+vec2(-.026,.061)*t).rgb;
			float swell=wave.g+curl.r-.97;
			float deep=smoothstep(.25,7.,edge+stone.r*1.4);
			vec3 sea=mix(vec3(.35,.91,.82),vec3(.025,.72,.751),deep);
			sea=mix(sea,vec3(.042,.37,.659),smoothstep(6.,25.,edge));
			sea+=swell*.105+.10*(stone.g-.5);
			float comb=abs(line-.08+wave.g*.115);
			float froth=(1.-smoothstep(.05,.33,comb))*(.56+.67*stone.g);
			froth+=smoothstep(.73,.85,wave.g+curl.g*.23)*exp(-abs(line)*1.24);
			sea+=vec3(.94,.97,.98)*smoothstep(.46,.72,swell+curl.g*.16);
			if(!economy){
				float glitter=texture(tide,uv*3.7+vec2(.13*t,.01*t)).g;
				sea+=smoothstep(.77,1.08,glitter+swell*.65)*.44;
			}
			sea=mix(sea,vec3(.82,.948,1.),smoothstep(55.,250.,length(p))*.67);
			sand=mix(sand,sea,smoothstep(-.06,.4,line));
			sand=mix(sand,vec3(1.,1.,.98),min(froth,1.));
		}
		rgb=sand;
	}
	ALBEDO=rgb;
}

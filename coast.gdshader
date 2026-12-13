shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D tide : filter_linear_mipmap,repeat_enable;
uniform sampler2D sky_map : filter_linear,repeat_enable;
uniform sampler2D ripples : filter_linear_mipmap,repeat_enable;
uniform sampler2D fronds : filter_linear,repeat_disable;
global uniform bool economy;
uniform float chair_scale=1.;
uniform vec2 vessel;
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
	// Finite horizon. Keep sky and sea in the same angular coordinates as
	// the camera cuts from the wide shot to the call.
	vec3 sun=normalize(vec3(-.311,.158,-1.));
	if(dir.y>-.001){
		float h=max(0.,dir.y);
		float az=atan(dir.x,-dir.z);
		vec3 cloud=texture(sky_map,vec2(.5+az/PI+.006*sin(t*.057),clamp(.997-h*1.94,.001,.997))).rgb;
		float glow=max(0.,dot(dir,sun));
		float disk=pow(glow,192.);
		rgb=mix(vec3(.81,.939,.99),vec3(.106,.538,.867),smoothstep(-.037,.205,h));
		rgb=mix(rgb,vec3(.035,.26,.634),smoothstep(.19,.62,h));
		rgb+=vec3(.26,.108,.028)*pow(glow,23.)+.19*smoothstep(.43,.92,cloud.b);
		vec3 cotton=mix(vec3(.58,.737,.874),vec3(1.,.992,.945),smoothstep(.04,.77,cloud.g/max(.08,cloud.r)));
		rgb=mix(rgb,cotton,cloud.r*.97);
		rgb+=vec3(.49,.29,.14)*disk+vec3(.6,.58,.47)*smoothstep(.99984,.99993,glow);
	}else{
		vec2 p=CAMERA_POSITION_WORLD.xz-dir.xz*CAMERA_POSITION_WORLD.y/dir.y;
		float edge=-p.y+p.x*.18-3.1+.36*sin(p.x*1.1);
		vec3 stone=texture(tide,p*.21).rgb;
		float line=edge+.37*sin(t*1.57+p.x*.53)+.43*(stone.r-.5);
		vec3 sand=vec3(1.,.872,.706)*(.87+.16*stone.r+.16*(stone.g-.5)+.22*(stone.b-.5));
		sand*=1.-.25*smoothstep(-1.1,-.28,edge);
		if(line<.42){
			vec2 q=mat2(vec2(.5817,-.8134),vec2(.8134,.5817))*p/chair_scale;
			float shade=soft_box(q-vec2(.21,.02),vec2(.47,1.31),.14);
			shade=max(shade,1.-smoothstep(.32,.43,length(q-vec2(1.12,-.06))));
			shade+=.38*soft_box(q-vec2(0.,.05),vec2(.36,1.18),.35);
			vec2 foot=vec2(abs(q.x)-.51,abs(q.y-.345)-.605);
			shade+=.86*(1.-smoothstep(.025,.146,length(foot)));
			shade+=.36*(1.-smoothstep(.11,.35,length(q-vec2(.977,.055))));
			vec2 shadow_uv=.5+p*.139+vec2(.006,.003)*sin(1.57*t+p.y*2.);
			float dapple=texture(fronds,clamp(shadow_uv,.001,.999)).r;
			float undergrowth=smoothstep(1.34,2.1,abs(p.x)+.54*(stone.r-.5))*(1.-smoothstep(.36,1.65,abs(p.y)));
			sand*=mix(vec3(1.),vec3(.38,.51,.69),clamp(.78*dapple+shade*.88+undergrowth,0.,1.21));
			if(!economy){
				vec3 detail=texture(tide,p*.81).rgb;
				sand*=.94+.10*detail.g+.17*(detail.b-.5);
			}
			sand=mix(sand,vec3(.86,.95,1.),smoothstep(-.89,-.14,line)*.31);
		}
		if(line>-.25){
			// Two wave trains, surface slope and refracted light share a texture.
			vec2 uv=p*vec2(.080,.101);
			vec3 wave=texture(ripples,uv+vec2(.009,-.038)*t).rgb;
			vec3 curl=texture(ripples,uv*vec2(1.69,1.52)+vec2(-.018,.047)*t).rgb;
			vec2 slope=(wave.xy+curl.yx*.64-.82);
			if(!economy) slope+=.16*(texture(tide,uv*vec2(.33,.86)-vec2(.0,.03*t)).rg-.5);
			vec3 water_n=normalize(vec3(slope.x*.22,1.,slope.y*.31));
			vec3 sky=reflect(dir,water_n);
			float deep=smoothstep(.25,7.,edge+stone.r*1.4);
			float reef=smoothstep(4.,24.,edge+4.*stone.r);
			vec3 sea=mix(vec3(.44,.9,.788),vec3(.016,.68,.67),deep);
			sea=mix(sea,vec3(.024,.274,.51),reef);
			sea*=.74+.4*stone.r+.24*slope.y;
			sea+=vec3(.31,.28,.18)*wave.z*curl.z*(1.-reef);
			vec3 bounce=mix(vec3(.9,.978,1.),vec3(.12,.55,.88),smoothstep(.02,.53,sky.y));
			// Distorted silhouettes below the two headlands and the drifting sloop.
			float island=smoothstep(.31,.5,abs(sky.x))*(1.-smoothstep(.03,.20,sky.y));
			bounce=mix(bounce,vec3(.11,.31,.32),island);
			vec2 hull=p-vessel;
			float trail=hull.y+.13;
			float sail=(1.-smoothstep(.24,.56,abs(hull.x+1.6*slope.x)+trail*.07))*smoothstep(-.4,.15,trail)*(1.-smoothstep(.1,6.,trail));
			sea=mix(sea,bounce,.055+.30*pow(max(0.,1.-abs(dir.y)),5.));
			sea=mix(sea,vec3(1.,.74,.51),.58*sail);
			sea*=.77+.23*smoothstep(.05,.46,length(hull*vec2(.45,1.)));
			float flash=max(0.,dot(sky,sun));
			sea+=vec3(1.,.91,.67)*(.14*pow(flash,42.)+1.11*pow(flash,823.));
			if(!economy){
				vec2 facet=textureLod(ripples,uv*3.71+vec2(.047*t,.023*t),min(3.,.14*length(p))).rg-.5;
				sea+=vec3(.63,.91,.98)*smoothstep(.29,.50,facet.y+slope.y*.51)*(.37+.51*deep)*(1.-reef);
			}
			sea=mix(sea,vec3(.52,.79,.96),smoothstep(85.,730.,length(p))*.64);
			float curl_line=line+wave.y*.17+stone.g*.15;
			float foam=1.-smoothstep(.03,.22,abs(curl_line-.17));
			foam+=smoothstep(.48,.83,wave.z+.2*curl.z)*exp(-abs(line)*1.32);
			foam+=.51*(1.-smoothstep(.012,.22,abs(edge-1.6+.62*sin(t*1.57+p.x*.71)+slope.y*.21)))*smoothstep(.28,.65,stone.g);
			sand=mix(sand,sea,smoothstep(-.07,.42,line));
			sand=mix(sand,vec3(1.,1.,.984),min(foam*(.49+.76*stone.g),1.));
		}
		rgb=sand;
	}
	ALBEDO=rgb;
}

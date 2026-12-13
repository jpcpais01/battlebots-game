shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D reef_map : filter_linear,repeat_disable;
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
	vec3 sun=normalize(vec3(-.197,.111,-1.));
	if(dir.y>-.001){
		float h=max(0.,dir.y);
		float az=atan(dir.x,-dir.z);
		vec2 uv=vec2((az+1.12)/3.+.013*sin(t*.036),clamp(1.-h*2.28,.001,.998));
		vec3 cloud=texture(sky_map,uv).rgb;
		float glow=max(0.,dot(dir,sun));
		float edge=pow(glow,128.);
		rgb=mix(vec3(.918,.973,.997),vec3(.077,.568,.902),smoothstep(-.037,.169,h));
		rgb=mix(rgb,vec3(.014,.194,.54),smoothstep(.129,.48,h));
		float wisps=smoothstep(.55,1.,cloud.b)*smoothstep(.05,.4,h);
		rgb=mix(rgb,vec3(.96,.979,1.),.29*wisps);
		rgb+=vec3(.32,.147,.05)*pow(glow,27.);
		float density=cloud.g/max(.04,cloud.r);
		vec3 cotton=mix(vec3(.335,.504,.71),vec3(.99,.991,.985),smoothstep(.04,.91,density));
		cotton+=vec3(.073,.028,.0)*smoothstep(.6,.9,density);
		cotton=mix(cotton,vec3(.885,.942,.97),.52*(1.-smoothstep(.012,.115,h)));
		rgb=mix(rgb,cotton,cloud.r);
		rgb=mix(rgb,vec3(1.,.871,.664),.68*edge);
		rgb+=vec3(.43,.198,.039)*pow(glow,498.)+vec3(.86,.78,.62)*smoothstep(.99984,.99992,glow);
	}else{
		vec2 p=CAMERA_POSITION_WORLD.xz-dir.xz*CAMERA_POSITION_WORLD.y/dir.y;
		float edge=-p.y+p.x*.18-3.1+.36*sin(p.x*1.1);
		vec3 stone=texture(tide,p*.21).rgb;
		float wash=sin(t*1.28+p.x*.49+.45*sin(p.x*1.73));
		float line=edge+.47*wash+.57*(stone.r-.5)+.19*(stone.g-.5);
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
			float roots=1.-smoothstep(.0,.57,abs(abs(p.x)-2.01)+.18*(stone.r-.5));
			shade+=.49*roots*(1.-smoothstep(.74,1.85,abs(p.y)));
			sand*=mix(vec3(1.),vec3(.38,.51,.69),clamp(.78*dapple+shade*.88+undergrowth,0.,1.21));
			if(!economy){
				vec3 detail=texture(tide,p*.81).rgb;
				sand*=.94+.10*detail.g+.17*(detail.b-.5);
			}
			sand=mix(sand,vec3(.86,.95,1.),smoothstep(-.89,-.14,line)*.31);
		}
		if(line>-.25){
			// Two wave trains, surface slope and refracted light share a texture.
			vec2 uv=p*vec2(.104,.145);
			// Wind ripples on top of two long, oblique swells.
			float swell=sin(1.71*p.y+.63*p.x-1.42*t+1.32*stone.r);
			float cross_sea=sin(2.84*p.y-.51*p.x-2.37*t);
			vec3 wave=texture(ripples,uv+vec2(.009,-.038)*t).rgb;
			vec3 curl=texture(ripples,uv*vec2(1.69,1.52)+vec2(-.018,.047)*t).rgb;
			vec2 slope=(wave.xy+curl.yx*.64-.82);
			if(!economy) slope+=.16*(texture(tide,uv*vec2(.33,.86)-vec2(.0,.03*t)).rg-.5);
			// World-space swells become subpixel at the horizon. Crossfade
			// to an angular ripple field before their specular starts aliasing.
			float distance_fade=smoothstep(.03,.134,-dir.y);
			slope+=distance_fade*vec2(.05*cross_sea,.085*swell+.041*cross_sea);
			if(distance_fade<1.){
				vec2 far_uv=vec2(atan(dir.x,-dir.z)*.84,dir.y*4.79);
				vec2 small=texture(ripples,far_uv+vec2(.017,-.052)*t).rg-.5;
				slope=mix(small*.78,slope,distance_fade);
			}
			vec3 water_n=normalize(vec3(slope.x*.25,1.,slope.y*.29));
			vec3 sky=reflect(dir,water_n);
			// A chart of the seabed moves only with view refraction. Its dark
			// pockets break up the colour between the sand shelf and reef.
			vec2 bed=(p+slope*.29)*vec2(.034,.061);
			vec3 coral=economy?stone:texture(tide,bed).rgb;
			float deep=smoothstep(.3,8.,edge-2.5*coral.r);
			float reef=smoothstep(8.,30.,edge+13.*coral.r+2.*stone.g);
			float shelf=smoothstep(.45,.86,coral.r+.29*stone.g)*smoothstep(1.,6.,edge);
			vec3 sea=mix(vec3(.44,.867,.76),vec3(.005,.687,.697),deep);
			sea=mix(sea,vec3(.009,.289,.541),reef);
			sea*=vec3(1.)-shelf*vec3(.58,.37,.22);
			sea*=.91+.18*stone.r+.16*slope.y;
			sea+=vec3(.35,.34,.28)*pow(wave.z*curl.z,.77)*(1.-reef);
			vec3 bounce=mix(vec3(.938,.989,1.),vec3(.126,.52,.86),smoothstep(.0,.36,sky.y));
			// The same azimuth strip drives both the mountain reflections and
			// shallow sand shelf. Project the reflection from the wave surface.
			float azimuth=atan(p.x,-p.y);
			float range_m=length(p);
			vec2 chart_uv=vec2((azimuth+1.4+.044*slope.x)/3.2,(range_m+.38*slope.y)/64.);
			vec4 profile=texture(reef_map,chart_uv);
			float crest=profile.b*90.;
			float to_peak=max(.0,crest-range_m);
			float hit=sky.y*to_peak/crest;
			float shade=smoothstep(.0,.034,profile.g*.22-max(0.,hit))*
				smoothstep(.0,3.,to_peak)*(1.-smoothstep(41.,71.,crest));
			bounce=mix(bounce,vec3(.046,.318,.307)+.21*max(.0,sky.y),shade);
			float beach=profile.r*profile.a;
			sea=mix(sea,vec3(.08,.76,.705),beach*.74);
			sea+=vec3(.31,.41,.38)*beach*beach*smoothstep(.41,.73,wave.z+.2*stone.g);
			vec2 hull=p-vessel;
			float trail=hull.y+.13;
			float sail=(1.-smoothstep(.24,.56,abs(hull.x+1.6*slope.x)+trail*.07))*smoothstep(-.4,.15,trail)*(1.-smoothstep(.1,6.,trail));
			sea=mix(sea,bounce,.039+.41*pow(max(0.,1.-abs(dir.y)),5.));
			sea=mix(sea,vec3(1.,.74,.51),.58*sail);
			sea*=.77+.23*smoothstep(.05,.46,length(hull*vec2(.45,1.)));
			float flash=max(0.,dot(sky,sun));
			sea+=vec3(1.,.91,.67)*(.087*pow(flash,83.)+1.12*pow(flash,1920.)*smoothstep(.009,.041,-dir.y));
			if(!economy){
				vec2 facet=textureLod(ripples,uv*3.71+vec2(.047*t,.023*t),min(3.,.14*length(p))).rg-.5;
				sea+=vec3(.63,.91,.98)*smoothstep(.29,.50,facet.y+slope.y*.51)*(.37+.51*deep)*(1.-reef);
			}
			sea=mix(sea,vec3(.57,.823,.971),(1.-smoothstep(.0,.035,-dir.y))*.68);
			// Retiring swash leaves a thin film with a broken, aerated lip.
			float lip=line+.21*(wave.y-.5)+.08*(stone.g-.5);
			float air=smoothstep(.34,.86,wave.b+.37*curl.b+stone.g*.21);
			float foam=1.-smoothstep(.0,.154,abs(lip-.03));
			foam+=air*(1.-smoothstep(.07,.82,lip))*.87;
			float breaker=edge-1.54+.82*sin(t*1.28+p.x*.56)+.39*slope.y+.56*(stone.r-.5);
			foam+=smoothstep(.18,.65,stone.g+.25*curl.z)*(1.-smoothstep(.04,.335,abs(breaker)))*(.3+.81*air);
			sand=mix(sand,sea,smoothstep(-.04,.36,line));
			sand=mix(sand,vec3(.98,1.,1.),min(foam*(.59+.65*stone.g),1.));
		}
		rgb=sand;
	}
	ALBEDO=rgb;
}

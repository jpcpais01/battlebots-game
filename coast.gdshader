shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D reef_map : filter_linear,repeat_disable;
uniform sampler2D tide : filter_linear_mipmap,repeat_enable;
uniform sampler2D sky_map : filter_linear,repeat_enable;
uniform sampler2D ripples : filter_linear_mipmap,repeat_enable;
uniform sampler2D sky_bounce : filter_linear,repeat_enable;
uniform sampler2D surf : filter_linear_mipmap,repeat_enable;
uniform float sea_time;
uniform sampler2D fronds : filter_linear,repeat_disable;
global uniform bool economy;
uniform float chair_scale=1.;
uniform vec2 vessel;
uniform vec2 vessel_pose; // heave and pitch
varying vec3 ray;
void vertex(){
	ray=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
float soft_box(vec2 p,vec2 size,float blur){
	return 1.-smoothstep(-blur,blur,length(max(abs(p)-size,0.))-.08);
}
void fragment(){
	vec3 dir=normalize(ray);
	float t=sea_time;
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
		// Phase travels toward the sand. The surge peaks just after a
		// breaker reaches the beach, then runs back down the slope.
		float beat=t*1.84-2.45;
		float wash=0.;
		float bend=0.;
		float line=edge;
		if(edge> -1.5 && edge<8.){
			bend=.42*sin(.92*p.x+.47*t)+.64*(stone.r-.5);
			if(edge<2.){
				float surge=beat+bend-1.21;
				wash=cos(surge)-.18*sin(2.*surge);
				line+=.55*wash+.42*(stone.r-.5)+.19*(stone.g-.5);
			}
		}
		vec3 sand=vec3(1.,.872,.706)*(.87+.16*stone.r+.16*(stone.g-.5)+.22*(stone.b-.5));
		float wet=smoothstep(-1.03,-.39,edge+.44*(stone.r-.5));
		sand*=1.-.34*wet;
		if(line<.52){
			vec2 q=mat2(vec2(.5817,-.8134),vec2(.8134,.5817))*p/chair_scale;
			float shade=soft_box(q-vec2(.21,.02),vec2(.47,1.31),.14);
			shade=max(shade,1.-smoothstep(.32,.43,length(q-vec2(1.12,-.06))));
			shade+=.38*soft_box(q-vec2(0.,.05),vec2(.36,1.18),.35);
			vec2 foot=vec2(abs(q.x)-.51,abs(q.y-.345)-.605);
			shade+=.86*(1.-smoothstep(.025,.146,length(foot)));
			vec2 stool=q-vec2(.977,.055);
			shade+=.32*(1.-smoothstep(.11,.35,length(stool)));
			// Sand darkens at each of the tripod feet even inside the
			// broad penumbra cast by the tabletop.
			stool.x=abs(stool.x);
			float pin=min(length(stool-vec2(.234,-.135)),length(stool-vec2(0.,.27)));
			sand*=.43+.57*smoothstep(.019,.098,pin);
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
			// A reflective film lingers on the darker exposed sand.
			float film=wet*smoothstep(-1.27,-.11,line);
			float glint=max(0.,dot(dir.xz,sun.xz));
			sand=mix(sand,vec3(.55,.79,.91),.49*film);
			sand+=vec3(.49,.39,.24)*film*smoothstep(.95,.995,glint);
		}
		if(line>-.25){
			// A directional swell and a faster oblique ripple train.
			// The stored negative gradients and elevation share a phase.
			vec2 uv=p*vec2(.109,.088);
			vec4 wave=texture(surf,uv+vec2(.012,-.059)*t,-.31);
			vec2 slope=wave.xy-.5;
			float height=wave.b-.5;
			float bubbles=wave.a;
			if(!economy){
				vec2 wind=mat2(vec2(.86,.51),vec2(-.51,.86))*uv;
				vec4 curl=texture(surf,wind*2.18+vec2(-.021,-.092)*t);
				slope+=mat2(vec2(.86,-.51),vec2(.51,.86))*(curl.xy-.5)*.49;
				height+=.36*(curl.b-.5);
				bubbles=mix(wave.a,curl.a,.7);
			}
			float range_m=length(p);
			float resolved=smoothstep(.016,.145,-dir.y);
			// Angular sampling keeps distant glints smaller than the swell.
			if(!economy && resolved<1.){
				vec2 far_uv=vec2(dir.x*1.72,dir.y*9.7);
				slope=mix((texture(surf,far_uv+vec2(.016,.052)*t).rg-.5)*.31,slope,resolved);
			}
			float phase=edge*1.65+beat+(bend+1.12*height)*(1.-smoothstep(3.,8.,edge));
			float crest=cos(phase);
			float face=sin(phase);
			float shore=1.-smoothstep(1.7,5.7,edge);
			float ridge=smoothstep(.41,1.,crest);
			// Steepen the leading face in shoal water. The swell and the
			// whitewater below use exactly the same moving crest.
			slope+=resolved*vec2(.13+.22*shore,-1.)*face*(.102+.31*shore*ridge);
			// Reduce foreshortening of tiny wind ripples by keeping their
			// projected footprint bounded as the view approaches grazing.
			vec2 facet=vec2(dir.x*4.71,-dir.y*7.8);
			vec3 fine=texture(ripples,facet+vec2(.031,.084)*t+height*.015).rgb;
			slope+=.26*(.4+.6*resolved)*(fine.xy-.5);
			vec3 water_n=normalize(vec3(slope.x*.29,1.,slope.y*.237));
			vec3 sky=reflect(dir,water_n);
			// A chart of the seabed moves only with view refraction. Its dark
			// pockets break up the colour between the sand shelf and reef.
			vec2 bed=(p+slope*.29)*vec2(.034,.061);
			vec3 coral=stone;
			if(!economy) coral=texture(tide,bed).rgb;
			float deep=smoothstep(.3,8.,edge-2.5*coral.r);
			float reef=smoothstep(8.,30.,edge+13.*coral.r+2.*stone.g);
			float shelf=smoothstep(.45,.86,coral.r+.29*stone.g)*smoothstep(1.,6.,edge);
			vec3 sea=mix(vec3(.29,.752,.656),vec3(.003,.638,.679),deep);
			sea=mix(sea,vec3(.018,.335,.554),reef);
			sea*=vec3(1.)-shelf*vec3(.58,.37,.22);
			sea*=.94+.14*stone.r+resolved*(.25*height+.21*slope.y);
			sea+=resolved*shore*ridge*vec3(-.084,.089,.057);
			// Shallow-water caustics move with both ripple trains. Fade
			// at the reef and where the camera can no longer resolve them.
			if(!economy){
				float ray_a=abs(height+.34*slope.x-.071);
				float ray_b=abs(bubbles+.46*slope.y-.43);
				float streak=1.-smoothstep(.003,.051,min(ray_a,ray_b));
				float trans=resolved*(1.-reef)*smoothstep(.7,2.4,edge);
				sea+=vec3(.15,.16,.098)*trans*(streak-.32)*(1.-.64*shelf);
			}
			sea+=vec3(.225,.247,.177)*fine.b*shore*(.46+.76*height);
			vec3 bounce;
			// The same azimuth strip drives both the mountain reflections and
			// shallow sand shelf. Project the reflection from the wave surface.
			float azimuth=atan(p.x,-p.y);
			vec2 chart_uv=vec2((azimuth+1.4+.044*slope.x)/3.2,(range_m+.38*slope.y)/64.);
			vec4 profile=texture(reef_map,chart_uv);
			float peak=max(.1,profile.b*90.);
			float to_peak=max(.0,peak-range_m);
			float hit=sky.y*to_peak/peak;
			float shade=smoothstep(.0,.034,profile.g*.22-max(0.,hit))*
				smoothstep(.0,3.,to_peak)*(1.-smoothstep(41.,71.,peak));
			if(!economy){
				vec2 cloud_uv=vec2((azimuth+1.12+.071*slope.x)/3.+.013*sin(t*.036),clamp(1.-sky.y*2.28,.001,.998));
				bounce=texture(sky_bounce,cloud_uv).rgb;
			}else{
				bounce=mix(vec3(.938,.989,1.),vec3(.126,.52,.86),smoothstep(.0,.36,sky.y));
			}
			bounce=mix(bounce,vec3(.059,.293,.311)+.26*max(.0,sky.y),shade);
			// Beyond the baked coves, fade the last texel instead of
			// extruding it as a triangular shelf out to the horizon.
			float beach=profile.r*profile.a*(1.-smoothstep(52.,64.,range_m));
			sea=mix(sea,vec3(.08,.76,.705),beach*.74);
			sea+=vec3(.31,.41,.38)*beach*beach*smoothstep(.41,.73,wave.z+.2*stone.g);
			// Reflect toward the plane of the sails. Each ripple sees
			// a different strip of hull, fabric or open sky.
			vec2 hull=p-vessel;
			float trail=hull.y/max(.15,-sky.z);
			if(trail>-.16 && trail<11. && abs(hull.x+trail*sky.x)<1.07){
				float sx=hull.x+trail*sky.x;
				float sy=sky.y*trail;
				float spread=.036+.026*max(0.,trail);
				// Undo the boat's heave and small pitch before testing the sail plan.
				sy-=vessel_pose.x;
				sx+=sy*vessel_pose.y;
				sy-=sx*vessel_pose.y;
				float main_height=clamp((sy-.364)/1.345,.0,1.);
				float luff=.748-.688*clamp((sy-.221)/1.329,.0,1.);
				float left=.039-(1.-main_height)*(.652+.31*main_height);
				float right=luff-.598*(1.-clamp((sy-.295)/1.255,.0,1.));
				float main_edge=max(max(left-sx,sx-.039),max(.38-sy,sy-1.71));
				float jib_edge=max(max(right-sx,sx-luff),max(.38-.21*sx-sy,sy-1.55));
				float canvas=1.-smoothstep(-spread,spread,min(main_edge,jib_edge));
				float stripe=sy-.29*sx;
				float orange=1.-smoothstep(.125,.125+spread,min(abs(stripe-.78),abs(stripe-1.43)*2.));
				vec3 fabric=mix(vec3(.979,.966,.9),vec3(1.,.352,.08),orange*step(sx,.039));
				float keel=(1.-smoothstep(.65,.75,abs(sx)))*(1.-smoothstep(.15,.23,sy));
				keel*=smoothstep(-.18,-.01,sy);
				bounce=mix(bounce,fabric,canvas);
				bounce=mix(bounce,mix(vec3(.043,.123,.205),vec3(.82,.83,.77),smoothstep(.11,.15,sy)),keel);
				sea*=.59+.41*smoothstep(.04,.44,length(hull*vec2(.41,1.)));
			}
			float fresnel=1.-clamp(-dot(dir,water_n),0.,1.);
			fresnel*=fresnel;
			sea=mix(sea,bounce,.029+.44*fresnel*fresnel);
			float flash=max(0.,dot(sky,sun));
			float halo=max(0.,1.-34.*(1.-flash));
			halo*=halo;
			halo*=halo;
			float sunpath=halo*halo;
			sunpath*=sunpath;
			sunpath*=sunpath;
			sea+=vec3(1.,.87,.59)*(.076*halo+1.14*sunpath*sunpath*smoothstep(.005,.041,-dir.y));
			sea=mix(sea,vec3(.57,.823,.971),(1.-smoothstep(.0,.035,-dir.y))*.68);
			// A broken ribbon of reflected light on the displacement ripples.
			if(abs(hull.x)<1. && abs(hull.y)<.51){
				float beam=.185*(1.-smoothstep(-.144,.734,hull.x)*.83);
				float rim=max(abs(hull.x)-.68,abs(hull.y)-beam)+.064*height;
				float ripple=1.-smoothstep(.002,.042,abs(rim-.036));
				sea=mix(sea,vec3(.78,.97,1.),ripple*smoothstep(.29,.78,bubbles+.21*fine.b)*.71);
			}
			sand=mix(sand,sea,smoothstep(-.035,.52,line));
			if(edge<5.7){
				// Lace is carried up the beach with the surge. The aerated
				// crest spills in patches and drains into a broken wake.
				vec2 flow=vec2(p.x*.28,(edge+.39*wash)*.35);
				float lace=texture(surf,flow+.025*slope+vec2(-.021,.055)*t,-.7).a;
				float lip=line+.26*height+.128*(lace-.4);
				float rim=1.-smoothstep(.005,.127,abs(lip-.034));
				float air=.66*lace+.34*bubbles;
				float pool=1.-smoothstep(.01,1.14,lip);
				float suds=smoothstep(.49-.33*pool,.71-.31*pool,air);
				float breaker=smoothstep(.64,1.06,crest+.47*height+.52*(air-.41));
				float froth=breaker*shore*smoothstep(.14,.81,line);
				float wake=shore*max(0.,face)*smoothstep(.29,.69,air);
				// A shaded trough under the leading edge and transmitted
				// turquoise light behind it make the height of the lip legible.
				float front=shore*ridge*smoothstep(.11,.67,line);
				sand*=1.-.47*front*smoothstep(.08,.61,-face);
				sand+=vec3(.014,.127,.089)*front*smoothstep(.0,.48,face);
				float foam=clamp(rim*.67+.66*pool*suds+1.17*froth*smoothstep(.16,.53,air)+.58*wake,0.,1.);
				foam*=smoothstep(-.13,-.014,lip);
				vec3 white=mix(vec3(.58,.789,.8),vec3(1.05,1.045,1.01),smoothstep(.18,.61,air+.16*rim));
				sand*=1.-.16*rim;
				sand=mix(sand,white,foam);
			}
		}
		rgb=sand;
	}
	ALBEDO=rgb;
}

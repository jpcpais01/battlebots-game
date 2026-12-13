shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D clouds : filter_linear,repeat_enable;
uniform sampler2D waves : filter_linear_mipmap,repeat_enable;
uniform sampler2D reflection : filter_linear_mipmap,repeat_disable;
uniform float time;
uniform float launch;
global uniform bool economy;
varying vec3 ray;
void vertex(){
	ray=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
void fragment(){
	vec3 d=normalize(ray);
	vec3 sun=normalize(vec3(-.108,.097,-1.));
	vec3 c;
	if(d.y>=-.008){
		float h=max(d.y,0.);
		float az=atan(d.x,-d.z);
		vec2 uv=vec2((az+1.23)/3.+.013*sin(time*.036),clamp(1.-h*2.28,.001,.998));
		vec3 cloud=texture(clouds,uv).rgb;
		float glow=max(0.,dot(d,sun));
		float edge=pow(glow,128.);
		c=mix(vec3(.918,.973,.997),vec3(.077,.568,.902),smoothstep(-.037,.169,h));
		c=mix(c,vec3(.014,.194,.54),smoothstep(.129,.48,h));
		float wisps=smoothstep(.55,1.,cloud.b)*smoothstep(.05,.4,h);
		c=mix(c,vec3(.96,.979,1.),.29*wisps);
		c+=vec3(.32,.147,.05)*pow(glow,27.);
		float density=cloud.g/max(.04,cloud.r);
		vec3 cotton=mix(vec3(.335,.504,.71),vec3(.99,.991,.985),smoothstep(.04,.91,density));
		cotton+=vec3(.073,.028,.0)*smoothstep(.6,.9,density);
		cotton=mix(cotton,vec3(.885,.942,.97),.52*(1.-smoothstep(.012,.115,h)));
		c=mix(c,cotton,cloud.r);
		c=mix(c,vec3(1.,.871,.664),.68*edge);
		c+=vec3(.43,.198,.039)*pow(glow,498.)+vec3(.86,.78,.62)*smoothstep(.99984,.99992,glow);
		c=mix(vec3(.989,.968,.913),c,smoothstep(-.008,.04,d.y));
	}else{
		// Intersect the actual river level, so the water stays registered
		// with the crossing piers as the showroom camera orbits.
		vec2 p=CAMERA_POSITION_WORLD.xz+d.xz*(-3.32-CAMERA_POSITION_WORLD.y)/d.y;
		vec2 uv=p*vec2(.046,.135);
		vec2 slope=texture(waves,uv+vec2(.007,-.021)*time).rg-.5;
		if(!economy)slope+=.56*(texture(waves,uv*2.43+vec2(-.024,.017)*time).gr-.5);
		vec3 r=reflect(d,normalize(vec3(.22*slope.x,1.,.245*slope.y)));
		// Reproject the reflected skyline from the mirrored eye onto a
		// plane through the quays. Keep the water and sun in world space.
		float t=(-19.5-CAMERA_POSITION_WORLD.z)/min(-.01,d.z);
		vec3 sample_point=CAMERA_POSITION_WORLD+vec3(d.x,-d.y,d.z)*t;
		sample_point.y-=2.*(CAMERA_POSITION_WORLD.y+3.32);
		vec2 projected=(sample_point.xy+vec2(.0,8.49))/25.7;
		projected+=vec2(.052,.109)*slope*(.13+1.93*abs(d.y));
		vec2 mirror_uv=vec2(.5+projected.x*.43242,1.-projected.y*1.48256);
		vec3 bay=textureLod(reflection,mirror_uv,economy?2.3:1.6).rgb;
		float fresnel=pow(1.-abs(d.y),4.);
		c=mix(bay*vec3(.69,.88,1.04),vec3(.017,.34,.422),.33-.27*fresnel);
		c+=vec3(.038,.114,.146)*slope.y;
		float glitter=max(0.,dot(r,sun));
		c+=vec3(1.,.735,.461)*(.31*pow(glitter,57.)+1.31*pow(glitter,710.));
		vec2 quay=p-vec2(0.,-20.4);
		quay.x=abs(quay.x)-5.64;
		float shadow=length(max(abs(quay)-vec2(3.21,3.55),vec2(0.)));
		c*=.47+.53*smoothstep(.0,1.08,shadow);
		float bridge=abs(p.y+14.5+.19*p.x);
		c*=.61+.39*smoothstep(.04,1.2,bridge);
		c*=.69+.31*smoothstep(-29.,-23.,p.y);
		c=mix(c,vec3(.597,.788,.886),smoothstep(27.,62.,-p.y));
		// Short prop wash trails the passenger launch in the near channel.
		float astern=launch-p.x;
		float beam=abs(p.y+10.6+.19*p.x);
		if(astern>-.95 && astern<4. && beam<1.6){
			float trail=beam+.093*slope.x;
			float wake=abs(trail-.22-.245*astern);
			float wash=(1.-smoothstep(.0,.17,wake))*(1.-smoothstep(.0,3.85,astern))*smoothstep(-.88,-.22,astern);
			float hull=(1.-smoothstep(.13,.41,beam))*(1.-smoothstep(.54,.89,abs(astern)));
			c=mix(c,vec3(.029,.111,.169),hull*.85);
			c=mix(c,vec3(.85,.96,1.),wash*(.64+.81*slope.y));
		}
		c=mix(c,vec3(.989,.968,.913),smoothstep(-.095,-.008,d.y));
	}
	ALBEDO=c;
}

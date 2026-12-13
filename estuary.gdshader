shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D clouds : filter_linear,repeat_enable;
uniform sampler2D waves : filter_linear_mipmap,repeat_enable;
uniform float time;
global uniform bool economy;
varying vec3 ray;
void vertex(){
	ray=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}
void fragment(){
	vec3 d=normalize(ray);
	vec3 sun=normalize(vec3(-.108,.097,-1.));
	float glint=max(0.,dot(d,sun));
	vec3 c;
	if(d.y>=-.008){
		float h=max(d.y,0.);
		float angle=atan(d.x,-d.z);
		vec3 cloud=texture(clouds,vec2(.5+angle/PI+.011*sin(time*.034),clamp(.992-h*2.15,.003,.997))).rgb;
		c=mix(vec3(1.,.835,.654),vec3(.176,.748,.998),smoothstep(-.024,.135,h));
		c=mix(c,vec3(.027,.42,.899),smoothstep(.115,.27,h));
		c+=vec3(.394,.096,.008)*pow(glint,35.)+.205*smoothstep(.41,.89,cloud.b);
		vec3 plume=mix(vec3(.823,.766,.764),vec3(1.,.993,.937),smoothstep(.07,.74,cloud.g/max(.1,cloud.r)));
		c=mix(c,plume,.91*cloud.r);
		c=mix(c,vec3(1.,.701,.331),.52*pow(glint,69.));
		c+=vec3(.51,.121,.023)*pow(glint,204.)+vec3(.56,.68,.78)*smoothstep(.99984,.99991,glint);
	}else{
		// Intersect the actual river level, so the water stays registered
		// with the crossing piers as the showroom camera orbits.
		vec2 p=CAMERA_POSITION_WORLD.xz+d.xz*(-3.32-CAMERA_POSITION_WORLD.y)/d.y;
		vec2 uv=p*vec2(.046,.135);
		vec2 slope=texture(waves,uv+vec2(.007,-.021)*time).rg-.5;
		if(!economy)slope+=.56*(texture(waves,uv*2.43+vec2(-.024,.017)*time).gr-.5);
		vec3 r=reflect(d,normalize(vec3(.22*slope.x,1.,.245*slope.y)));
		c=mix(vec3(.073,.248,.322),vec3(.207,.554,.674),smoothstep(.03,.46,r.y));
		float glitter=max(0.,dot(r,sun));
		c+=vec3(1.,.735,.461)*(.42*pow(glitter,57.)+1.25*pow(glitter,620.));
		// Darken the water under the glazed quays, with the same slope
		// perturbing the bands of reflected windows and the sun glitter.
		vec2 quay=p-vec2(0.,-20.4);
		quay.x=abs(quay.x)-5.64;
		float shadow=length(max(abs(quay)-vec2(3.21,3.55),vec2(0.)));
		c*=.47+.53*smoothstep(.0,1.08,shadow);
		float tower=abs((d.x+slope.x*.11)/d.z);
		float shade=smoothstep(.019,.051,abs(tower-.174));
		c*=.52+.48*shade;
		c+=vec3(.94,.553,.202)*(1.-shade)*smoothstep(.08,.51,slope.y);
		float bridge=abs(p.y+14.5+.19*p.x);
		c*=.61+.39*smoothstep(.04,1.2,bridge);
		c*=.69+.31*smoothstep(-29.,-23.,p.y);
		c=mix(c,vec3(.597,.788,.886),smoothstep(27.,62.,-p.y));
		c=mix(c,vec3(1.,.84,.654),smoothstep(-.07,-.008,d.y));
	}
	ALBEDO=c;
}

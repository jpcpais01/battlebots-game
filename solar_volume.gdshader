shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler3D turbulence : filter_linear,repeat_enable;
uniform vec3 mouth;
uniform vec3 flow;
uniform vec4 time_span;
uniform float spacing;
uniform float impinge;
global uniform bool economy;
varying vec3 local_point;
void vertex(){
	local_point=((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-mouth)*time_span.w;
}

void fragment(){
	float t=time_span.x;
	float off=time_span.y;
	float reach=time_span.z;
	float cool=smoothstep(.0,.21,off);
	vec3 p=local_point;
	p.y-=off*.84;
	float x=dot(p,flow);
	float u=clamp(x/max(.28,reach),0.,1.);
	float splash=impinge*smoothstep(.31,.91,u);
	// The trailing edge sweeps outwards after the wrist shuts off.
	float tail=1.-smoothstep(.0,.084,max(0.,off-x*.105));
	float front=1.-smoothstep(reach*.73,reach+.28,x);
	float rear=smoothstep(-.05,.045,x);
	vec3 radial_pos=p-flow*x;
	float bounds=.27+u*.88+off*.27;
	if(x<-.055 || x>reach+.28 || abs(radial_pos.x)>bounds || abs(radial_pos.z)>bounds ||
		radial_pos.y < -bounds*.72 || radial_pos.y > bounds+.62)discard;
	// Roll hot gas into slower rising eddies. The two noise fields
	// advect at different speeds, anchored to the simulated shot clock.
	vec3 q=p-flow*(t*2.35);
	vec2 curl=texture(turbulence,q*.39-vec3(0.,t*.38,0.)).rg-.5;
	float width=.071+.303*u+.18*splash;
	vec3 center=flow*x+vec3(0.,u*u*(.245+.116*impinge),0.);
	vec3 warp=vec3(curl.x,curl.y,curl.y-curl.x)*(.053+u*.61);
	vec3 w=p-center+warp;
	vec2 eddy=texture(turbulence,q*.69+warp*.45+vec3(.3,-t*.86,.1)).rg-.5;
	float detail=eddy.y;
	if(!economy)detail+=.52*(texture(turbulence,q*1.87+warp-vec3(0.,t*1.16,0.)).r-.5);
	float radial=length(w-flow*dot(w,flow));
	float shell=radial/width;
	float fuel=front*rear*tail;
	float fire=(1.02-shell*.85+1.04*detail+.55*eddy.x)*fuel;
	float heat=clamp(fire*1.39+.35-.57*u-.48*cool,0.,1.);
	// Incandescent center, ragged orange flame sheets and dark tips.
	vec3 flame=mix(vec3(.77,.064,.006),vec3(1.,.34,.012),smoothstep(.0,.46,heat));
	flame=mix(flame,vec3(1.,.865,.22),smoothstep(.4,.8,heat));
	flame=mix(flame,vec3(1.,.993,.875),smoothstep(.74,1.,heat));
	float hot=smoothstep(.025,.35,fire)*(.71+.53*heat);
	float haze=front*rear*tail*max(0.,1.-shell*.59)*.48;
	// Buoyant rolling smoke remains at the last world-space sample when
	// the arm withdraws. The underside picks up the light of the burst.
	float roll=smoothstep(.04,.48,t);
	vec3 smoke_p=p-center;
	smoke_p.y-=(.1+.49*u)*roll;
	smoke_p-=flow*dot(smoke_p,flow);
	float soot=texture(turbulence,(p+warp-vec3(0.,t*.96,0.))*.59).r;
	float cloud=length(smoke_p+warp*.64)/(.16+.49*u+.19*off+.081*splash);
	float smoke=smoothstep(.0,.67,.34+soot*1.24+.52*curl.x-cloud);
	smoke*=smoothstep(.09,.54,x)*front*roll*(1.-smoothstep(.18,.83,off));
	float glow=(1.-cool)*max(0.,1.-radial*1.47);
	vec3 ash=mix(vec3(.051,.042,.044),vec3(.46,.456,.463),clamp(soot+.27*smoke_p.y,0.,1.));
	ash+=vec3(.63,.204,.026)*glow;
	float burn=hot*9.+haze*2.;
	float shade=smoke*(3.52+1.23*cool)*(1.-hot*.81);
	float density=burn+shade;
	ALBEDO=(ash*shade+flame*hot*9.+vec3(1.,.18,.014)*haze*2.)/max(.001,density);
	ALPHA=1.-exp(-density*spacing);
}

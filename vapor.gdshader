shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
uniform sampler2D turbulence : filter_linear_mipmap,repeat_disable;
global uniform vec3 room_light;
varying vec4 params;
void vertex(){params=INSTANCE_CUSTOM;}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	vec2 uv=UV*.52+params.yz*.4;
	vec2 mist=texture(turbulence,uv).rg;
	if(params.x<.25){
		// Curl smaller eddies into a low-frequency body as it expands.
		// Seed and elapsed time come from the same replay clock as the jet.
		vec2 swirl=vec2(params.w*.18,-params.w*.13)+(mist-.5)*.24;
		vec2 detail=texture(turbulence,UV*.37+params.zy*.24+swirl+.12).rg;
		float density=.64*mist.r+.36*detail.r;
		float edge=d+(density-.48)*.84+(mist.g-.5)*.19;
		float body=1.-smoothstep(.035,.97,edge);
		float light=.61+.31*density+.16*detail.g+.137*(1.-UV.y);
		ALBEDO=COLOR.rgb*light;
		ALPHA=body*(.19+.7*smoothstep(.22,.69,density))*COLOR.a;
	}else if(params.x<.75){
		// Irregular enamel flakes, with a bright sheared edge on one side.
		float cut=max(abs(p.x+.27*p.y),abs(p.y-.34*p.x))+.23*(mist.r-.5);
		ALBEDO=COLOR.rgb+vec3(.54,.62,.7)*smoothstep(.59,.82,cut)*max(0.,p.y);
		ALPHA=(1.-smoothstep(.76,.97,cut))*COLOR.a;
	}else{
		// Dark hydraulic fluid with a thin edge reflecting the arena LEDs.
		float radius=d+.81*(mist.r-.5);
		float edge=smoothstep(.47,.69,radius)*(1.-smoothstep(.69,.78,radius));
		ALBEDO=vec3(.014,.019,.032)+vec3(.32,.43,.55)*edge*max(0.,-p.y)+.055*mist.g;
		ALBEDO+=vec3(.68,.81,.94)*(1.-smoothstep(.0,.087,dot(p+vec2(.24,.34),p+vec2(.24,.34))));
		ALPHA=(1.-smoothstep(.67,.89,radius))*COLOR.a;
	}
	ALBEDO*=room_light;
}

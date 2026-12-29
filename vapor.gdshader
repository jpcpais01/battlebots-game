shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
uniform sampler2D turbulence : filter_linear_mipmap,repeat_disable;
uniform sampler2D plume_atlas : filter_linear_mipmap,repeat_disable;
global uniform vec3 room_light;
varying vec4 params;
void vertex(){params=INSTANCE_CUSTOM;}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	vec2 uv=UV*.52+params.yz*.4;
	vec2 mist=texture(turbulence,uv).rg;
	if(params.x<.25){
		// Integrated light and thickness of one of sixteen small volumes.
		// Advect the surface while the denser center of the puff rises.
		vec2 tile=floor(min(params.yz,vec2(.999))*4.);
		vec2 swirl=(mist-.5)*(.08+.27*params.w);
		vec2 q=clamp(UV+swirl,vec2(.021),vec2(.979));
		vec4 plume=texture(plume_atlas,(tile+q)*.25);
		float light=plume.r*1.12+.071*(1.-p.y)+.154*mist.g;
		ALBEDO=COLOR.rgb*light;
		ALPHA=plume.a*(1.-smoothstep(.59,.98,d))*COLOR.a;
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

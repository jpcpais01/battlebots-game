shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix;
uniform sampler2D turbulence : filter_linear_mipmap,repeat_disable;
varying vec3 params;
void vertex(){params=INSTANCE_CUSTOM.xyz;}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	vec2 uv=UV*.52+params.yz*.4;
	vec2 mist=texture(turbulence,uv).rg;
	if(params.x<.5){
		float cloud=1.-smoothstep(.03,1.,d+(mist.r-.48)*.7);
		float light=.6+.48*mist.r+.087*mist.g+.12*(1.-UV.y);
		ALBEDO=COLOR.rgb*light;
		ALPHA=cloud*smoothstep(.18,.73,mist.r)*COLOR.a;
	}else{
		// Dark hydraulic fluid with a thin edge reflecting the arena LEDs.
		float radius=d+.57*(mist.r-.5);
		float edge=smoothstep(.47,.69,radius)*(1.-smoothstep(.69,.78,radius));
		ALBEDO=vec3(.014,.019,.032)+vec3(.19,.28,.37)*edge*max(0.,p.y)+.055*mist.g;
		ALPHA=(1.-smoothstep(.67,.89,radius))*COLOR.a;
	}
}

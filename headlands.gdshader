shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D slopes : filter_linear_mipmap,repeat_disable;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float range_m=length(world-CAMERA_POSITION_WORLD);
	float mist=.044+.675*smoothstep(24.,76.,range_m);
	vec3 air=mix(vec3(.29,.674,.813),vec3(.69,.847,.947),smoothstep(27.,81.,range_m));
	vec3 lit=COLOR.rgb;
	if(UV.y>0.){
		lit=texture(slopes,UV,-.63).rgb;
		// Darken the open canopy where the longer east face catches the sun.
		lit*=mix(vec3(1.),vec3(.86,.78,.785),smoothstep(.0,12.,world.x));
		lit=mix(lit,vec3(.18,.44,.55),.28*smoothstep(48.,64.,range_m));
		mist+=.15*exp(-world.y*.82);
		lit=mix(vec3(.918,.836,.68),lit,smoothstep(.02,.118,world.y));
	}
	ALBEDO=mix(lit,air,mist);
}

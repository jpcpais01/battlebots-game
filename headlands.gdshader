shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D rock : filter_linear_mipmap,repeat_disable;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec4 land=texture(rock,UV);
	if(land.a<.5)discard;
	float distance_to_view=length(world-CAMERA_POSITION_WORLD);
	float mist=.097+.68*smoothstep(16.,58.,distance_to_view);
	vec3 air=mix(vec3(.39,.718,.863),vec3(.71,.875,.961),smoothstep(27.,62.,distance_to_view));
	vec3 lit=land.rgb*vec3(.93,1.,.945);
	lit+=vec3(.011,.062,.087)*(1.-lit.r);
	ALBEDO=mix(lit,air,mist+.085*(1.-smoothstep(.15,2.7,world.y)));
}

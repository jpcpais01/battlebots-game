shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D slopes : filter_linear_mipmap,repeat_disable;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float range_m=length(world-CAMERA_POSITION_WORLD);
	float mist=.024+.79*smoothstep(27.,78.,range_m);
	vec3 air=mix(vec3(.32,.68,.77),vec3(.69,.85,.94),smoothstep(27.,77.,range_m));
	vec3 lit=COLOR.rgb;
	if(UV.y>0.){
		lit=texture(slopes,UV,-.36).rgb;
		mist+=.09*(1.-smoothstep(.0,1.7,world.y));
		lit=mix(vec3(.87,.815,.65),lit,smoothstep(.02,.13,world.y));
	} else if (UV.y<-.01) {
		// Distant shrubs reuse canopy variation from the foothill atlas.
		vec2 shrubs=fract(world.xy*vec2(.127,.71)+world.z*.124);
		vec3 detail=texture(slopes,vec2(.48+.39*shrubs.x,.946+.043*shrubs.y)).rgb;
		lit=lit*(.43+1.53*detail.g)+vec3(.11,.12,.02)*(-UV.y);
	}
	ALBEDO=mix(lit,air,clamp(mist,0.,1.));
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
varying vec3 shape;
void vertex(){
	shape=INSTANCE_CUSTOM.xyz;
}
void fragment(){
	// Distance to a line with rounded caps. The penumbra widens with height.
	vec2 p=abs(UV*2.-1.);
	p.y=max(0.,p.y*(shape.x+1.)-shape.x);
	float d=dot(p,p);
	float coverage=1.-smoothstep(shape.y,1.,d);
	ALBEDO=COLOR.rgb;
	// Reflected color diffuses away from the deck contact (UV.y = 1).
	ALPHA=coverage*COLOR.a*(1.-shape.z*(1.-UV.y)*.88);
}

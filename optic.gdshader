shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float streak;
void vertex(){
	streak=INSTANCE_CUSTOM.x;
}

void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	float falloff=1.-smoothstep(.0,1.,d);
	float glint=streak/(1.+112.*p.y*p.y);
	ALBEDO=mix(COLOR.rgb,vec3(1.),.38/(1.+36.*d));
	ALPHA=COLOR.a*falloff*(1./(1.+6.*d)+glint*.52);
}

shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform float age;
varying float heat;
void vertex(){
	float t=age-.18-UV2.x*1.03;
	float spread=(VERTEX.z-.59)*12.;
	float speed=4.2+5.23*UV2.y;
	heat=smoothstep(0.,.03,t)*(1.-smoothstep(.31,.53+UV2.y*.39,t));
	t=clamp(t-UV.y*(.006+.012*UV2.x),0.,1.);
	VERTEX.y+=t*(speed-9.6*t);
	VERTEX.x+=spread*t*1.23+sign(VERTEX.x)*.51*t+(UV.x-.5)*(.008+.015*UV2.y);
	VERTEX.z+=.45*t*sin(41.*UV2.x);
}
void fragment(){
	ALBEDO=mix(vec3(1.,.235,.035),COLOR.rgb,heat);
	ALPHA=heat*(1.-UV.y*.74);
}

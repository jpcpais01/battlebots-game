shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float star;
void vertex(){star=INSTANCE_CUSTOM.x;}
void fragment(){
	vec2 p=abs(UV*2.-1.);
	float energy=1.-smoothstep(.0,1.,p.x*p.x+p.y*p.y);
	float white=pow(max(0.,energy),6.);
	if(star>.5){
		energy=energy*energy;
		white=energy*(.23+.72/(1.+112.*p.y*p.y)+.36/(1.+152.*p.x*p.x));
		energy*=.23+.77*white;
	}
	ALBEDO=mix(COLOR.rgb,vec3(1.,.945,.766),white*.88);
	ALPHA=COLOR.a*energy;
}

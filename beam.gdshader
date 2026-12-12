shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
varying float factor;
void vertex(){
	factor=UV.y;
	VERTEX.x+=.39*sin(TIME*.56+VERTEX.x*.58+VERTEX.z*.4)*factor;
}
void fragment(){
	float side=1.-smoothstep(.0,.5,abs(UV.x-.5));
	ALBEDO=COLOR.rgb;
	ALPHA=.222*side*(1.-factor)*(1.-factor*.68);
}

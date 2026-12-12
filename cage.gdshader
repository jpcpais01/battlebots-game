shader_type spatial;
render_mode unshaded,cull_disabled;
// The fence is thin in screen space. Light the rails and links per vertex.
varying vec3 tint;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 n=MODEL_NORMAL_MATRIX*NORMAL;
	float lit=.67+abs(n.y)*.43;
	float gleam=max(0.,dot(normalize(CAMERA_POSITION_WORLD-p),normalize(vec3(p.x,-2.,p.z)))*-1.);
	float glint=.5+.5*cos(p.x*3.1+p.z*2.7);
	float halo=smoothstep(.71,1.,gleam)*(.016+.098*glint);
	tint=COLOR.rgb*lit+vec3(.51,.76,.98)*halo;
	if(COLOR.a>.92) tint=COLOR.rgb*1.14;
}
void fragment(){ ALBEDO=tint; }

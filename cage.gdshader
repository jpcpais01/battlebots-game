shader_type spatial;
render_mode unshaded,cull_disabled;
// The fence is thin in screen space. Light the rails and links per vertex.
uniform bool venue;
varying vec3 tint;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 n=MODEL_NORMAL_MATRIX*NORMAL;
	vec3 eye=normalize(CAMERA_POSITION_WORLD-p);
	if(venue){
		// The satin steel catches the upper softbox on the rolled edges.
		// Keep the black rubber pads dark under the fluorescent strips.
		vec3 ray=reflect(-eye,n);
		float key=max(0.,dot(n,vec3(-.396,.867,.301)));
		float cap=smoothstep(.33,.9,ray.y);
		float glint=1.-smoothstep(.005,.145,abs(ray.y-.36));
		float silver=smoothstep(.094,.265,COLOR.g);
		float rim=1.-abs(dot(eye,n));
		float bounce=.48+.31*smoothstep(.13,1.96,p.y);
		tint=COLOR.rgb*(bounce+.36*key);
		tint+=vec3(.62,.81,1.)*(.041+.15*silver)*(cap+.97*glint+.45*rim*rim);
		tint+=vec3(.1,.068,.04)*key*silver;
		if(COLOR.a>.92) tint=COLOR.rgb*(.85+.22*abs(dot(n,eye)));
	}else{
		float lit=.67+abs(n.y)*.43;
		float gleam=max(0.,dot(eye,normalize(vec3(p.x,-2.,p.z)))*-1.);
		float glint=.5+.5*cos(p.x*3.1+p.z*2.7);
		float halo=smoothstep(.71,1.,gleam)*(.016+.098*glint);
		tint=COLOR.rgb*lit+vec3(.51,.76,.98)*halo;
		if(COLOR.a>.92) tint=COLOR.rgb*1.14;
	}
}
void fragment(){ ALBEDO=tint; }

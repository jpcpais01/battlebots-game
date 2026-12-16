shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int place;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
varying flat vec3 state;
varying flat float particle;
void vertex(){
	state=INSTANCE_CUSTOM.xyz;
	float t=state.x;
	float force=state.y;
	float k=VERTEX.z;
	particle=k;
	vec2 q=UV*2.-1.;
	vec3 p;
	if(k<.5){
		float radius=place==2 ? .24+.66*sqrt(t)*force : .29+.18*force;
		p=vec3(q.x,0.,q.y)*radius;
	}else{
		float a=k*2.39996+state.z*TAU;
		float noise=fract(k*.3457+state.z);
		float v=(.58+noise)*sqrt(force);
		float h=t*(v*1.52-4.9*t);
		float r=.084+(.39+v)*t;
		float w=(.004+.009*noise)*min(1.,force+.31)*step(.0,h);
		vec3 eye=normalize((CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX));
		vec3 across=normalize(cross(eye,vec3(0.,1.,0.)));
		vec3 up=cross(across,eye);
		p=vec3(cos(a)*r,h,sin(a)*r)+(q.x*across+q.y*up*(place==2?1.9:1.))*w;
	}
	VERTEX=p;
}
void fragment(){
	vec2 q=UV*2.-1.;
	float fade=(1.-smoothstep(.0,1.42,state.x))*min(1.,state.y+.23);
	if(particle>.5){
		ALBEDO=place==2?vec3(.69,.91,1.):place==1?vec3(.93,.73,.47):vec3(1.,.79,.49);
		ALPHA=(1.-smoothstep(.16,1.,dot(q,q)))*fade*(place==3?.37:.89);
	}else{
		float fleck=texture(grain,UV*.63+state.z).b-.5;
		if(place==2){
			float d=length(q)+.15*fleck;
			float line=1.-smoothstep(.005,.046,abs(d-.86));
			float second=1.-smoothstep(.0,.033,abs(d-.61));
			ALBEDO=mix(vec3(.33,.86,1.),vec3(.96,.41,.69),smoothstep(-.7,.7,q.x));
			ALPHA=(line+.47*second)*fade*.51*(1.-smoothstep(.1,.77,state.x));
		}else{
			vec2 boot=abs(q)*vec2(1.69,1.);
			float shape=1.-smoothstep(.38,.72,length(max(boot-.24,vec2(0.)))+.27*fleck);
			float tread=smoothstep(-.4,.4,cos(q.y*32.+abs(q.x)*9.));
			ALBEDO=vec3(.126,.074,.026);
			ALPHA=shape*fade*(place==1?.34:.105)*(.73+.32*tread+.33*fleck);
		}
	}
}

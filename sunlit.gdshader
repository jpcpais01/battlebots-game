shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform bool furniture=false;
uniform float raised;
uniform float upright;
uniform bool leaves=false;
uniform bool glass=false;
varying vec3 wp;
varying vec3 normal_world;
varying vec3 local;
void vertex(){
	local=VERTEX;
	if(leaves){
		float wind=sin(VERTEX.x*1.9+VERTEX.z*.4+TIME*1.62);
		VERTEX.xz+=vec2(.072,.048)*wind*smoothstep(.4,2.8,VERTEX.y);
		VERTEX.y+=.041*sin(TIME*2.15+VERTEX.z*2.7+VERTEX.x)*smoothstep(.3,1.7,VERTEX.y);
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
	vec3 n=normalize(normal_world);
	if(dot(n,v)<0.)n=-n;
	vec3 sun=normalize(vec3(-.74,.94,.33));
	vec2 p=local.xy+local.z*vec2(.4,.9);
	vec3 noise=texture(grain,p*1.18).rgb;
	float diffuse=max(0.,dot(n,sun));
	float scatter=leaves?.3*abs(dot(n,sun)):0.;
	float spec=pow(max(0.,dot(reflect(-v,n),sun)),24.);
	vec3 col=COLOR.rgb*(vec3(.56,.65,.79)+vec3(.63,.53,.42)*diffuse+scatter+.22*n.y);
	col*=.91+noise.r*.18+.14*(noise.g-.5)+.1*(noise.b-.5);
	col+=.24*spec;
	if(furniture){
		vec2 q=local.xz;
		float shade=0.;
		if(q.x<.61){
			// Soft contact occlusion of the thigh rails, back and feet.
			float axis=abs(abs(q.x)-.24);
			float legs=1.-smoothstep(.085,.245,axis);
			float back=1.-smoothstep(.16,.47,abs(q.x-.06));
			shade=mix(back*(1.-.73*upright),legs,smoothstep(.04,.54,q.y));
			shade*=1.-smoothstep(1.19,1.52,q.y);
			shade=max(shade,.74*(1.-smoothstep(.065,.19,abs(abs(q.x)-.49)))*(1.-smoothstep(.47,.62,local.y)));
		}else{
			vec2 d=q-vec2(.977,.055);
			if(local.y<.6)shade=.72;
			else if(local.y<.73)shade=1.-smoothstep(.12,.25,length(d*vec2(1.,.84)));
			else{
				d=mat2(vec2(.992,.13),vec2(-.13,.992))*d;
				shade=(1.-smoothstep(0.,.028,length(max(abs(d)-vec2(.094,.18),0.))))*(1.-raised);
			}
		}
		col*=mix(vec3(1.),vec3(.39,.49,.59),shade);
	}
	if(glass){
		vec3 r=reflect(-v,n);
		float y=r.y+local.y*3.+.15*sin(24.*local.x);
		col=mix(vec3(.01,.025,.074),vec3(.035,.48,.58),smoothstep(-.34,.1,y));
		col=mix(col,vec3(.01,.04,.11),smoothstep(.1,.45,y));
		col+=vec3(.94,.77,.53)*pow(max(0.,dot(r,normalize(vec3(-.28,.45,1.)))),30.);
		col+=.29*smoothstep(.86,.95,cos(36.*local.x-21.*local.y+v.x*3.));
	}
	if(COLOR.a>.97) col=COLOR.rgb;
	float haze=smoothstep(4.,38.,length(wp-CAMERA_POSITION_WORLD));
	ALBEDO=mix(col,vec3(.68,.882,.96),.83*haze);
}

shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform bool furniture=false;
uniform float raised;
uniform float upright;
uniform bool leaves=false;
uniform bool flock=false;
uniform sampler2D fibres : filter_linear_mipmap,repeat_enable;
varying vec3 wp;
varying vec3 normal_world;
varying vec3 local;
void vertex(){
	local=VERTEX;
	if(flock){
		float wing=COLOR.a-.55;
		float beat=sin(TIME*4.4+VERTEX.z*4.);
		VERTEX.y+=wing*(.49*beat-.24);
	}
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
	if(leaves){
		float lit=clamp(.24+.63*dot(n,sun)+.32*n.y,0.,1.);
		float scatter_light=max(0.,dot(-v,sun));
		float occlusion=smoothstep(.04,.64,wp.y);
		vec3 leaf_tint=mix(vec3(.24,.45,.54),vec3(1.47,1.34,.83),lit);
		leaf_tint+=vec3(.46,.29,.06)*scatter_light*scatter_light;
		vec3 rib=texture(grain,vec2(wp.x+wp.z,wp.y)*vec2(.5,4.)).rgb;
		col=COLOR.rgb*leaf_tint*(.51+.49*occlusion)*(.69+.44*noise.r+.26*rib.g);
		col+=vec3(.95,.94,.71)*spec*.29;
		if(COLOR.r>COLOR.g && wp.y>.74){
			vec3 bark=texture(fibres,vec2(wp.x+wp.z,wp.y)*vec2(1.7,.58)).rgb;
			float bands=sin(wp.y*127.+noise.r*5.)*.064;
			col=COLOR.rgb*(.49+diffuse*.71+bands+.58*(bark.r-.5)+.28*(bark.g-.5));
			col+=vec3(.17,.18,.13)*pow(abs(dot(n,v)),2.)*.38;
		}
	}
	if(furniture){
		vec2 q=local.xz;
		// Woven canvas, teak slats and foil along the hardback edges.
		float shade=0.;
		bool table=q.x>.59 && local.y<.645;
		if((table || q.x<.59) && COLOR.r>COLOR.g*1.27 && COLOR.g>.119 && COLOR.b<COLOR.g*.8){
			vec2 plank=vec2(local.z+local.y,local.x);
			if(table){
				float board=floor((q.y-.055)/.083+.5);
				plank=q+vec2(.191*board,.134*board)+vec2(.0,local.y-.643);
			}
			vec3 fibre=texture(fibres,plank*vec2(.89,1.56)).rgb;
			col*=.57+.758*fibre.g+.11*fibre.b;
			col+=vec3(.16,.109,.067)*pow(max(0.,dot(reflect(-v,n),sun)),8.);
			if(table && local.y>.639){
				float ring=abs(length(q-vec2(.977,.055))-.347);
				float aa=max(.0001,fwidth(ring));
				col=mix(col,vec3(.994,.792,.386),(1.-smoothstep(.0007,.0019+aa,ring))*.002/(.002+aa));
			}
		}else if(abs(q.x)<.49){
			vec2 weave=vec2(local.x,local.z+local.y)*1800.;
			vec2 woven=sin(weave)*max(vec2(0.),1.-fwidth(weave)*.32);
			col*=.87+.22*noise.b+.065*noise.g+.06*(woven.x+woven.y);
		}
		if(q.x>.61 && local.y>.646 && COLOR.b>.5 && COLOR.r>.8){
			col*=.89+.10*sin(local.y*872.)+.07*noise.g;
		}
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
			else if(local.y<.645){
				vec2 book=mat2(vec2(.971,-.238),vec2(.238,.971))*(d-vec2(.017,.012));
				shade=1.-smoothstep(.0,.049,length(max(abs(book)-vec2(.166,.212),0.)));
			}else if(local.y<.73)shade=1.-smoothstep(.12,.25,length(d*vec2(1.,.84)));
			else{
				d=mat2(vec2(.992,.13),vec2(-.13,.992))*d;
				shade=(1.-smoothstep(0.,.028,length(max(abs(d)-vec2(.094,.18),0.))))*(1.-raised);
			}
		}
		col*=mix(vec3(1.),vec3(.39,.49,.59),shade);
	}
	// The coconut is marked in vertex alpha so the drink stays one batch.
	if(abs(COLOR.a-.45)<.008){
		float a=atan(local.x,local.z)/TAU;
		vec2 uv=vec2(a,local.y*1.4);
		vec3 fibre=texture(fibres,uv).rgb;
		float rough=fibre.r+.39*(fibre.b-.5);
		vec3 shell=mix(vec3(.146,.051,.023),vec3(.674,.342,.115),smoothstep(.13,.94,rough));
		float dry=smoothstep(.073,.13,local.y+.008*fibre.r);
		shell=mix(shell,vec3(.827,.512,.227),dry*.8);
		col=shell*(.48+.65*diffuse+.22*n.y)*(.9+.16*noise.r)+.11*spec;
	}
	if(COLOR.a>.97) col=COLOR.rgb;
	float distance_to_eye=length(wp-CAMERA_POSITION_WORLD);
	float haze=smoothstep(6.,51.,distance_to_eye);
	ALBEDO=mix(col,vec3(.612,.835,.95),.89*haze);
}

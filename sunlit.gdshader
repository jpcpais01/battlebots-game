shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform bool furniture=false;
uniform float raised;
uniform float upright;
uniform bool leaves=false;
uniform bool islets=false;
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
			float bands=sin(wp.y*151.+noise.r*7.)*.07;
			col=COLOR.rgb*(.62+diffuse*.71+bands+.43*(rib.g-.5));
		}
	}
	if(islets){
		// Spatially continuous stone strata cut through the canopy on steep faces.
		vec2 uv=wp.xy+wp.z*vec2(.38,.47);
		vec3 field=texture(grain,uv*.17).rgb;
		vec3 rock=texture(grain,wp.xy*vec2(.82,.11)).rgb;
		float detail=.57*noise.g+.43*noise.r;
		float exposed=smoothstep(.48,.74,rock.r+.21*field.r-.34*abs(n.y));
		float verdant=smoothstep(.17,.95,field.r*.54+detail*.63);
		float light=.27+.46*diffuse+.39*detail;
		vec3 trees=mix(vec3(.012,.124,.103),vec3(.42,.64,.14),verdant);
		vec3 cliffs=mix(vec3(.175,.242,.252),vec3(.91,.814,.64),rock.g);
		col=mix(trees,cliffs,exposed)*light;
		if(COLOR.r>.8) col=mix(vec3(.91,.97,.952),vec3(.94,.837,.63),smoothstep(.0,.06,wp.y));
		if(COLOR.r<.15) col=trees*(.68+.54*detail);
		col*=.77+.38*smoothstep(.21,.62,field.g);
	}
	if(furniture){
		vec2 q=local.xz;
		// Woven canvas, teak slats and foil along the hardback edges.
		float shade=0.;
		if(COLOR.r>COLOR.g*1.27 && COLOR.g>.22 && COLOR.b<COLOR.g*.75){
			vec2 plank=local.xz;
			if(q.x<.61) plank=vec2(local.z+local.y,local.x);
			vec3 fibre=texture(grain,plank*vec2(.28,3.8)).rgb;
			col*=.73+.27*fibre.r+.27*fibre.g;
			if(q.x>.61 && local.y>.642 && local.y<.646){
				float seam=abs(fract((q.y-.055)*10.)-.5);
				float aa=min(.24,fwidth(q.y)*10.);
				col*=1.-.59*(1.-smoothstep(.0,.026+aa,seam))*.026/(.026+aa);
				float ring=abs(length(q-vec2(.977,.055))-.353);
				col=mix(col,vec3(.98,.78,.39),(1.-smoothstep(.001,.0035+aa*.07,ring))*.036/(.036+aa));
			}
		}else if(q.x<.48 && q.x>-.48){
			col*=.87+.22*noise.b+.065*noise.g;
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
		float y=r.y*.59+local.y*4.+.12*sin(24.*local.x);
		col=mix(vec3(.01,.025,.074),vec3(.025,.69,.76),smoothstep(-.34,.1,y));
		col=mix(col,vec3(.01,.04,.11),smoothstep(.1,.45,y));
		col+=vec3(.94,.77,.53)*pow(max(0.,dot(r,normalize(vec3(-.28,.45,1.)))),30.);
		col+=vec3(.38,.64,.74)*smoothstep(.92,.99,cos(36.*local.x-21.*local.y+v.x*3.))*.61;
		col+=vec3(.23,.48,.68)*smoothstep(.32,.98,y)*.56;
	}
	if(COLOR.a>.97) col=COLOR.rgb;
	float distance_to_eye=length(wp-CAMERA_POSITION_WORLD);
	float haze=smoothstep(6.,51.,distance_to_eye);
	ALBEDO=mix(col,vec3(.612,.835,.95),.89*haze);
}

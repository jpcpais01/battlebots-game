shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 wp;
varying vec3 lp;
varying vec3 wn;
void vertex(){
	lp=VERTEX;
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	vec3 n=normalize(wn);
	vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
	vec3 r=reflect(-v,n);
	float rim=1.-abs(dot(n,v));
	float top=max(0.,dot(n,vec3(-.44,.78,.45)));
	float soft=max(0.,dot(n,vec3(.85,.38,.35)));
	float edge=pow(max(0.,dot(n,vec3(.48,.65,-.59))),3.);
	vec3 strip=vec3(.65,.84,1.)*(smoothstep(.06,.09,r.y)*(.24+.54*smoothstep(.57,.60,r.y))+.18*smoothstep(-.46,-.41,-r.y));
	strip+=vec3(.4,.72,.95)*smoothstep(.83,.85,abs(r.x))*.78;
	strip+=vec3(.96,.98,1.)*pow(max(0.,dot(r,vec3(-.48,.76,.44))),24.)*2.;
	vec3 c=COLOR.rgb*(vec3(.29,.33,.41)+vec3(1.,.945,.84)*top*.93+vec3(.43,.58,.76)*soft);
	c+=strip*(.12+COLOR.rgb*.22)+edge*vec3(.59,.83,1.)+rim*rim*vec3(.24,.45,.67);
	c+=vec3(.95,.28,.05)*pow(max(0.,dot(n,vec3(-.81,.06,-.58))),5.)*.84;
	c*=smoothstep(-.13,.37,wp.y)*.45+.55;
	float brushing=fract(52.982*fract(dot(floor(lp*485.),vec3(.06711,.005837,.053))));
	c*=.935+brushing*.07;
	c*=.93+.09*smoothstep(-.2,.26,lp.y);
	c+=vec3(.32,.44,.55)*smoothstep(.87,.98,abs(r.z))*smoothstep(.04,.055,r.y)*.45;
	ALBEDO=mix(c,COLOR.rgb*1.52,step(.8,COLOR.a));
}

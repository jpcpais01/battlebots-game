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
float line_light(float k,float w){return 1.-smoothstep(w,w+.071,abs(k));}
void fragment(){
	vec3 n=normalize(wn);
	vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
	vec3 r=reflect(-v,n);
	float rim=1.-abs(dot(n,v));
	float lum=dot(COLOR.rgb,vec3(.3,.55,.15));
	float steel=1.-smoothstep(.064,.228,max(COLOR.r,COLOR.g)-min(COLOR.b,COLOR.r));
	float brush=fract(52.982*fract(dot(floor(lp*405.),vec3(.06711,.005837,.053))));
	float brushed=fract(72.82*fract(dot(floor(lp*vec3(16.,361.,24.)),vec3(.01713,.0858,.193))));
	float top=max(0.,dot(n,vec3(-.44,.78,.45)));
	float soft=max(0.,dot(n,vec3(.85,.38,.35)));
	float edge=pow(max(0.,dot(n,vec3(.48,.65,-.59))),3.);
	vec3 strip=vec3(.55,.79,1.)*(line_light(r.y-.3,.105)*.71+line_light(r.y-.72,.025)+line_light(r.y+.29,.023)*.4);
	strip+=vec3(.6,.81,1.)*pow(max(0.,r.y),4.);
	strip+=vec3(.52,.8,1.)*smoothstep(.82,.92,abs(r.x))*.69;
	strip+=vec3(.96,.98,1.)*pow(max(0.,dot(r,vec3(-.48,.76,.44))),54.)*3.1;
	float wear=smoothstep(.72,.96,brushed)*step(.89,brush);
	vec3 base=mix(COLOR.rgb,vec3(.63,.66,.68),wear*.245);
	vec3 c=base*(vec3(.24,.28,.34)+vec3(1.,.945,.84)*top*.94+vec3(.46,.58,.76)*soft);
	c+=strip*(.055+base*.16+steel*lum*.296)+edge*vec3(.54,.81,1.)+rim*rim*vec3(.19,.34,.51);
	c+=vec3(.95,.29,.066)*pow(max(0.,dot(n,vec3(-.81,.06,-.58))),5.)*.82;
	c*=smoothstep(-.23,.48,wp.y)*.48+.52;
	c*=.935+brush*.064+brushed*.027;
	c*=.89+.14*smoothstep(-.21,.2,lp.y);
	c=pow(max(c,vec3(0.)),vec3(1.09));
	ALBEDO=mix(c,COLOR.rgb*1.52,step(.8,COLOR.a));
}

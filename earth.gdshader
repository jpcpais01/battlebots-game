shader_type spatial;
render_mode unshaded;
uniform sampler2D continents:filter_linear_mipmap;
varying vec3 local;
float random2(vec2 p){
	vec3 p3=fract(p.xyx*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float noise(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(random2(i),random2(i+vec2(1,0)),f.x),mix(random2(i+vec2(0,1)),random2(i+1.),f.x),f.y);
}
float terrain(vec2 p){
	return .49*noise(p)+.256*noise(p*2.1)+.14*noise(p*4.32)+.078*noise(p*9.1)+.051*noise(p*21.4);
}
void vertex(){local=VERTEX;}
void fragment(){
	vec3 dir=normalize(local);
	vec2 p=vec2(atan(dir.x,dir.z)/6.2831853+.5,.5-asin(dir.y)/3.1415926);
	float h=terrain(p*140.);
	float humidity=terrain(p*44.);
	float land=texture(continents,p+.015*(h-.51)).a;
	vec3 sea=mix(vec3(.016,.09,.21),vec3(.04,.31,.51),humidity*.83+land*.25);
	float snow=smoothstep(.88,1.04,abs(dir.y)+h*.093);
	float desert=smoothstep(.59,.76,humidity+.28-1.6*abs(abs(dir.y)-.42));
	vec3 soil=mix(vec3(.113,.29,.206),vec3(.8,.65,.42),desert);
	vec3 earth=mix(sea,soil*(h*.95+.53),smoothstep(.15,.55,land));
	float cover=terrain(p*27.+h*.71+vec2(TIME*.006,0.));
	earth=mix(earth,vec3(.91,.97,1.),max(snow,smoothstep(.52,.81,cover)*.85));
	float light=smoothstep(-.52,.62,dot(NORMAL,vec3(-.72,.59,.32)));
	float air=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
	ALBEDO=earth*(.21+light*.89)+air*vec3(.28,.65,1.)+vec3(.016,.047,.094);
}

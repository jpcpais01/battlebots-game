shader_type spatial;
render_mode unshaded;
uniform sampler2D continents:filter_linear_mipmap,repeat_disable;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
varying vec3 local;

void vertex(){local=VERTEX;}

void fragment(){
	vec3 dir=normalize(local);
	vec2 p=vec2(atan(dir.x,dir.z)/6.2831853+.5,.5-asin(dir.y)/3.1415926);
	vec4 soil=texture(weather,p);
	float h=soil.r;
	float wet=soil.g;
	vec2 coast=p+.011*(soil.rg-.5);
	float land=smoothstep(.15,.55,texture(continents,coast).a);
	float shelf=textureLod(continents,coast,3.8).a;
	vec3 sea=mix(vec3(.011,.056,.129),vec3(.047,.212,.37),wet);
	sea+=vec3(.043,.39,.39)*shelf;
	float lat=abs(dir.y);
	float snow=smoothstep(.88,.993,lat+.122*(h-.43));
	float desert=smoothstep(.14,.41,.83-wet-1.6*abs(lat-.43));
	float ridge=smoothstep(.5,.79,h);
	vec3 forest=mix(vec3(.17,.245,.14),vec3(.036,.16,.122),wet);
	vec3 rock=mix(forest,vec3(.762,.572,.338),desert);
	rock=mix(rock,vec3(.51,.48,.41),ridge*.8);
	rock*=.56+.9*h;
	vec3 earth=mix(sea,rock,land);
	earth=mix(earth,vec3(.79,.875,.94),max(snow,land*ridge*ridge*smoothstep(.41,.9,lat)));
	// Clouds have a raised sunward edge and a shadow at a small offset.
	vec2 cloud_uv=p+vec2(TIME*.0014,0.);
	float cloud=texture(weather,cloud_uv).b;
	float back=texture(weather,cloud_uv+vec2(-.0016,-.0029)).b;
	float cover=smoothstep(.484,.761,cloud);
	earth*=1.-.41*smoothstep(.48,.74,back);
	vec3 sun=normalize(vec3(-.84,.48,.41));
	float incidence=dot(NORMAL,sun);
	float daylight=smoothstep(-.24,.66,incidence);
	vec3 color=earth*(.117+daylight*1.039);
	float highlight=pow(max(0.,dot(NORMAL,normalize(sun+VIEW))),84.);
	color+=vec3(.71,.81,.87)*highlight*(1.-land)*(1.-snow)*(.37+.62*h);
	color+=vec3(1.,.61,.248)*soil.a*land*(1.-daylight)*1.62;
	vec3 cloud_light=mix(vec3(.032,.056,.102),vec3(.92,.958,.984),daylight);
	color=mix(color,cloud_light*(.865+.73*(cloud-back)),cover);
	float rim=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	color+=vec3(.07,.24,.46)*rim*rim*(.41+daylight);
	color+=vec3(.34,.637,.96)*pow(rim,5.)*(.46+.64*daylight);
	ALBEDO=color+vec3(.009,.015,.031);
}

shader_type spatial;
render_mode unshaded;
uniform sampler2D continents:filter_linear_mipmap,repeat_disable;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
varying vec3 local;

void vertex(){local=VERTEX;}

void fragment(){
	vec3 dir=normalize(local);
	vec2 p=vec2(atan(dir.x,dir.z)/6.2831853+.5,.5-asin(clamp(dir.y,-1.,1.))/3.1415926);
	// Longitude wraps at the date line. Keep that discontinuity out of
	// derivative-based mip selection as Tokyo and Sydney turn into view.
	vec2 dx=dFdx(p), dy=dFdy(p);
	dx.x-=round(dx.x);
	dy.x-=round(dy.x);
	vec4 soil=textureGrad(weather,p,dx,dy);
	vec3 detail=textureGrad(weather,p*3.47,dx*3.47,dy*3.47).rgb-.5;
	float h=soil.r+.22*detail.r;
	float wet=soil.g;
	vec2 coast=p+.009*(soil.rg-.5)+.004*detail.rg;
	float land=smoothstep(.15,.64,textureGrad(continents,coast,dx,dy).a);
	float shelf=textureLod(continents,coast,4.2).a;
	vec3 sea=mix(vec3(.009,.049,.119),vec3(.034,.175,.321),wet);
	sea+=vec3(.058,.383,.36)*shelf*(.74+.55*h);
	float lat=abs(dir.y);
	float snow=smoothstep(.92,.997,lat+.12*(h-.43));
	float desert=smoothstep(.12,.37,.866-wet-1.6*abs(lat-.43));
	float ridge=smoothstep(.48,.79,h);
	vec3 forest=mix(vec3(.244,.296,.173),vec3(.041,.185,.133),wet);
	vec3 rock=mix(forest,vec3(.815,.613,.379),desert);
	rock=mix(rock,vec3(.54,.51,.47),ridge*.75);
	float relief=h-textureGrad(weather,p-vec2(.0016,.002),dx,dy).r;
	rock*=.56+.9*h+.78*relief;
	vec3 earth=mix(sea,rock,land);
	earth=mix(earth,vec3(.74,.831,.898),max(snow,land*ridge*ridge*smoothstep(.38,.87,lat)));

	vec3 sun=normalize(vec3(-.84,.48,.41));
	float incidence=dot(NORMAL,sun);
	float daylight=smoothstep(-.22,.62,incidence);
	float horizon=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	// The high cloud deck drifts faster than the lower layer. Offset its
	// shadow in screen space so it stays sunward through a globe turn.
	vec2 uv=p+vec2(TIME*.0014,0.);
	vec2 shift=clamp(-dx*.85-dy*.54,vec2(-.005),vec2(.005));
	vec2 wind=uv*2.7+vec2(TIME*.0017,0.);
	float mist=textureGrad(weather,wind,dx*2.7,dy*2.7).b-.5;
	float cloud=textureGrad(weather,uv,dx,dy).b+.24*mist;
	float back=textureGrad(weather,uv+shift,dx,dy).b;
	float cover=smoothstep(.485,.774,cloud);
	float shade=smoothstep(.46,.77,back);
	float sheen=pow(max(0.,dot(NORMAL,normalize(sun+VIEW))),78.);
	earth+=vec3(.77,.85,.89)*sheen*(1.-land)*(1.-snow)*(.37+.62*h);
	vec3 color=earth*(.099+daylight*1.12)*(1.-.52*shade);
	color+=vec3(1.,.597,.224)*soil.a*land*(1.-daylight)*1.95;
	vec3 lit=mix(vec3(.033,.061,.123),vec3(.94,.97,.99),daylight);
	color=mix(color,lit*(.84+.78*(cloud-back)+.14*mist),cover);
	// Low-angle haze softens detail near the limb without whitening the poles.
	color+=vec3(.037,.133,.27)*horizon*horizon*(.55+daylight);
	color+=vec3(.039,.196,.48)*pow(horizon,4.)*(.35+.68*daylight);
	color+=vec3(.48,.76,1.)*pow(horizon,11.)*(.23+.72*daylight);
	ALBEDO=color+vec3(.009,.015,.031);
}

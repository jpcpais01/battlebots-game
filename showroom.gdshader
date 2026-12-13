shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 accent = vec3(.32,.85,1.);
uniform float pulse;
uniform sampler2D bay : filter_linear_mipmap,repeat_disable;
uniform vec4 landing;
varying vec3 world;
varying vec3 normal_world;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world = MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	vec3 n=normalize(normal_world);
	vec3 ray=normalize(CAMERA_POSITION_WORLD-world);
	if(dot(n,ray)<0.)n=-n;
	vec3 r=reflect(-ray,n);
	float rim=1.-abs(dot(ray,n));
	float edge=pow(clamp(1.-abs(r.y-.17),0.,1.),8.);
	vec3 tint=mix(vec3(.28,.47,.59),vec3(.71,.56,.37),smoothstep(-.27,.64,r.x));
	vec3 c=COLOR.rgb*(.25+.71*max(0.,dot(n,normalize(vec3(-.6,.8,.2)))));
	c+=tint*(.08+rim*rim*.23+edge*.35);
	c+=vec3(.51,.57,.59)*smoothstep(.85,.91,r.y);
	// A soft environment response on metal. The lock and the large
	// machined faces pick up adjacent towers as the doors rotate.
	vec2 uv=vec2(.5+r.x*.48,.52-.83*r.y);
	vec3 sky=textureLod(bay,uv,2.7).rgb;
	c+=sky*(.18+.34*rim)*(.26+.74*edge);
	c+=vec3(.89,.64,.34)*pow(max(0.,dot(r,normalize(vec3(-.57,.14,.82)))),38.);
	float radial_width=fwidth(length(world.xz));
	if(COLOR.a>.92) {
		c=COLOR.rgb;
		if(c.g>.9 && c.b>.9) c=mix(accent,vec3(1.),.14+.52*pulse);
	}else if(abs(world.y+.008)<.002 && abs(n.y)>.99 && length(world.xz)<1.53){
		float d=length(world.xz);
		float strip=pow(max(0.,1.-abs(d-1.09)),5.);
		c=vec3(.04,.053,.063)+tint*.125+accent*strip*(.061+pulse*.22);
		float angle=atan(world.z,world.x);
		float grain=.5+.5*cos(d*321.)*(1.-smoothstep(.004,.012,radial_width));
		float ticks=smoothstep(.70,.98,cos(angle*120.))*smoothstep(1.206,1.22,d)*(1.-smoothstep(1.26,1.27,d));
		float bevel=smoothstep(1.417,1.43,d)*(1.-smoothstep(1.489,1.515,d));
		float sheen=pow(max(0.,cos(angle*2.+1.2)),6.)*.53+.47;
		vec3 polish=textureLod(bay,vec2(.5+.41*r.x,.43+world.z*.19),3.7).rgb;
		c+=polish*(.05+.24*smoothstep(.51,1.3,d))+.023*grain;
		c+=vec3(.22,.37,.45)*sheen*(.19+bevel);
		c+=accent*(ticks*.58+.16*strip*strip);
		c*=.77+.23*smoothstep(.34,1.,d);
	}
	if(abs(world.y-landing.y)<.005 && abs(world.z-landing.z)<.55){
		vec2 local=(world.xz-landing.xz)*vec2(2.9,5.1);
		c*=1.-.73*landing.w*(1.-smoothstep(.12,1.,dot(local,local)));
	}
	ALBEDO=c;
}

shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 accent = vec3(.32,.85,1.);
uniform float pulse;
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
	vec3 r=reflect(-ray,n);
	float rim=1.-abs(dot(ray,n));
	float edge=pow(clamp(1.-abs(r.y-.17),0.,1.),8.);
	vec3 tint=mix(vec3(.28,.47,.59),vec3(.71,.56,.37),smoothstep(-.27,.64,r.x));
	vec3 c=COLOR.rgb*(.25+.71*max(0.,dot(n,normalize(vec3(-.6,.8,.2)))));
	c+=tint*(.08+rim*rim*.23+edge*.35);
	c+=vec3(.51,.57,.59)*smoothstep(.85,.91,r.y);
	if(COLOR.a>.92) {
		c=COLOR.rgb;
		if(c.g>.9 && c.b>.9) c=mix(accent,vec3(1.),.14+.52*pulse);
	}else if(abs(world.y+.008)<.003){
		float d=length(world.xz);
		float strip=pow(max(0.,1.-abs(d-1.09)),5.);
		c=vec3(.04,.053,.063)+tint*.125+accent*strip*(.061+pulse*.22);
		c+=vec3(.15,.19,.23)*pow(max(0.,1.-abs(world.x+.44)),4.);
	}
	if(abs(world.y-landing.y)<.005 && abs(world.z-landing.z)<.55){
		vec2 local=(world.xz-landing.xz)*vec2(2.9,5.1);
		c*=1.-.73*landing.w*(1.-smoothstep(.12,1.,dot(local,local)));
	}
	ALBEDO=c;
}

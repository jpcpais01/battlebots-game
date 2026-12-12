shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 accent = vec3(.32,.85,1.);
uniform float pulse;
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
	vec3 tint=mix(vec3(.16,.42,.9),vec3(1.,.22,.47),smoothstep(-.27,.64,r.x));
	vec3 c=COLOR.rgb*(.25+.71*max(0.,dot(n,normalize(vec3(-.6,.8,.2)))));
	c+=tint*(.08+rim*rim*.23+edge*.35);
	c+=vec3(.62,.67,.85)*smoothstep(.85,.91,r.y);
	if(COLOR.a>.92) {
		c=COLOR.rgb;
		if(c.g>.9 && c.b>.9) c=mix(accent,vec3(1.),.14+.52*pulse);
	}else if(abs(world.y+.008)<.003){
		float d=length(world.xz);
		float strip=pow(max(0.,1.-abs(d-1.09)),5.);
		c=vec3(.052,.073,.135)+tint*.19+accent*strip*(.16+pulse*.26);
		c+=vec3(.18,.26,.4)*pow(max(0.,1.-abs(world.x+.44)),4.);
	}
	ALBEDO=c;
}

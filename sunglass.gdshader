shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D palms : filter_linear,repeat_disable;
uniform sampler2D sky_map : filter_linear,repeat_enable;
varying vec3 eye;
varying vec3 norm;
void vertex(){
	eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	norm=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	vec3 n=normalize(norm);
	vec3 v=normalize(eye);
	vec3 r=reflect(-v,n);
	float az=atan(r.x,r.z)+.95;
	// Ocean band, bright sand, distant land and overhead palm canopy.
	float height=r.y+.073;
	vec3 c=mix(vec3(.073,.135,.16),vec3(.864,.612,.302),smoothstep(-.46,-.13,height));
	c=mix(c,vec3(.043,.739,.725),smoothstep(-.145,-.097,height));
	c=mix(c,vec3(.004,.093,.227),smoothstep(-.11,.02,height));
	float shore=.019+.021*cos(az*12.)+.012*cos(az*34.);
	c=mix(c,vec3(.014,.093,.111),smoothstep(-.022,.0,height)*(1.-smoothstep(.0,.018,height-shore)));
	vec3 sky=mix(vec3(.996,.956,.799),vec3(.019,.384,.764),smoothstep(.04,.44,height));
	vec2 cloud=texture(sky_map,vec2(.5+az*.27,clamp(1.05-height*1.63,.02,.99))).rg;
	sky=mix(sky,vec3(.72,.849,.99),cloud.g);
	c=mix(c,sky,smoothstep(.0,.019,height-shore));
	vec2 uv=vec2(.5+.51*sin(az),.88-.93*height);
	float shadow=texture(palms,uv).r*smoothstep(.15,.43,height);
	c*=1.-.91*shadow*(1.-smoothstep(.72,.96,r.y));
	c=mix(c,vec3(.035,.12,.246),smoothstep(.69,.94,r.y));
	float edge=pow(1.-abs(dot(v,n)),3.);
	float highlight=pow(max(0.,dot(r,normalize(vec3(-.9,.26,.57)))),108.);
	c=c*vec3(.36,.737,.886)+vec3(.016,.038,.091);
	c*=.47+.45*smoothstep(-.19,.25,height);
	c+=vec3(.026,.154,.193)*smoothstep(-.32,.19,height)*(1.-smoothstep(.24,.56,height));
	ALBEDO=c+vec3(.51,.68,.78)*edge+vec3(.99,.88,.72)*highlight;
}

shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D horizon : source_color, filter_linear_mipmap, repeat_enable;
uniform float wind;
varying vec3 ray;
void vertex() {
	ray = VERTEX;
}
void fragment(){
	vec3 d = normalize(ray);
	float a = atan(d.x, -d.z) - .42;
	float v = d.y / max(.001,length(d.xz));
	vec2 uv = vec2(a/TAU, clamp(.5-v/1.5,.002,.998));
	// Separate the drifting high cirrus and the slow cloud inversion
	// from the static ridgeline. Keep the seam sharp on a full orbit.
	uv.x += wind * (.00064*smoothstep(.22,.6,v) - .0013*smoothstep(.06,.3,-v));
	vec3 sky = textureLod(horizon,uv,0.).rgb;
	sky = mix(sky,vec3(.11,.34,.57),smoothstep(.59,.87,v));
	sky = mix(sky,vec3(.68,.77,.84),smoothstep(.44,1.08,-v));
	// Keep the high snow fields cool in shade and light the west ridge
	// with the same low sun as the platform. Preserve distant haze.
	float west = max(0.,dot(d,normalize(vec3(-.94,.39,-.35))));
	float ridge = 1.-smoothstep(.06,.41,abs(v));
	vec3 depth = (sky-vec3(.69,.73,.77))*1.41+vec3(.58,.68,.78);
	sky = mix(sky,depth, ridge*.78);
	float corona = west*west;
	corona *= corona;
	corona *= corona;
	float halo = corona*corona;
	sky += vec3(.34,.20,.068)*(corona*.48 + halo*halo);
	sky += vec3(1.,.88,.59)*smoothstep(.99962,.99985,west);
	ALBEDO = sky;
}

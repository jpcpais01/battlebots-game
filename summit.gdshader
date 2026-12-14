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
	ALBEDO = sky;
}

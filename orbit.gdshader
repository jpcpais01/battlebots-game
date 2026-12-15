shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A single distant sky pass. The limb follows the ray's closest approach
// to the actual sphere, including the offset lens on very wide screens.
varying vec3 ray;
varying flat vec3 center;
void vertex(){
	center = MODELVIEW_MATRIX[3].xyz;
	ray = (INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0., 1.)).xyz;
	POSITION = vec4(VERTEX.xy, -0.99999, 1.);
}

vec3 hash(vec2 id){
	vec3 p = fract(id.xyx * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

void fragment(){
	vec3 dir = normalize(ray);
	vec3 offset = cross(dir, center);
	float altitude = max(0., length(offset) / 1.36 - 1.);
	vec3 limb = normalize(cross(dir, offset));
	float sun = clamp(.5 + .5 * dot(limb, vec3(-.84,.5,.18)), 0., 1.);
	float glare = sun * sun;
	vec3 night = vec3(.008, .016, .038);
	vec2 field = ray.xy * (34. / abs(ray.z));
	vec3 noise = hash(floor(field));
	vec2 point = fract(field) - .2 - .6 * noise.xy;
	float star = smoothstep(.88, 1., noise.z) * exp2(-dot(point,point)*990.);
	night += vec3(.35,.47,.58) * star;
	night += vec3(.023,.078,.164) * exp2(-altitude * 2.4) * (.23 + glare);
	vec3 haze = vec3(.06,.32,.82) * exp2(-altitude * 31.);
	haze += vec3(.36,.63,.94) * exp2(-altitude * 126.);
	haze += vec3(.10,.31,.52) * exp2(-altitude * 8.) * glare;
	ALBEDO = night + haze * (.12 + .93 * glare);
}

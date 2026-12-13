shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://ar_field.gdshaderinc"

// One tight receiver per fighter. Union the occluders before blending
// with the camera so a stack of armor cannot darken the same light twice.
uniform vec4 links[32];
uniform float density;
varying vec2 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	float coverage = 0.;
	for(int i=0; i<16; i++){
		vec4 line = links[2*i];
		vec4 profile = links[2*i+1];
		vec2 rel = point - line.xy;
		float t = clamp(dot(rel, line.zw) * profile.x, 0., 1.);
		vec2 gap = rel - line.zw*t;
		float opacity = clamp(profile.y - dot(gap,gap)*profile.z, 0., 1.);
		coverage = max(coverage, opacity*profile.w);
	}
	float shade = ground_light(point);
	ALBEDO = vec3(.022, .025, .032);
	ALPHA = density * coverage * shade * shade;
}

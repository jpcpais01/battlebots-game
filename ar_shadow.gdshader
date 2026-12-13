shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
#include "res://ar_field.gdshaderinc"

uniform sampler2D silhouette : filter_linear, repeat_disable;
uniform vec2 inverse_span;
uniform float softness;
uniform float density;
uniform bool ar;
varying vec2 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	// Estimate blocker height on both sides of the edge. Transparent
	// samples contain no height, including at a subpixel bevel or tip.
	vec2 probe = inverse_span * min(.19, .009 + softness * 1.18);
	vec2 center = texture(silhouette, UV).ra;
	vec2 depth = center * 4.;
	depth += texture(silhouette, UV + probe * vec2(.92, .38)).ra;
	depth += texture(silhouette, UV + probe * vec2(-.38, .92)).ra;
	depth += texture(silhouette, UV - probe * vec2(.92, .38)).ra;
	depth += texture(silhouette, UV - probe * vec2(-.38, .92)).ra;
	float coverage = 0.;
	if (depth.y > .001) {
		float height = 5. * depth.x / depth.y;
		// Integrate a disk of light in floor units, independent of the
		// projected map aspect or how close the observer gets in AR.
		vec2 r = inverse_span * min(.28, .009 + height * softness);
		float sum = 2. * center.y;
		sum += texture(silhouette, UV + r * vec2(.397, .133)).a;
		sum += texture(silhouette, UV - r * vec2(.397, .133)).a;
		sum += texture(silhouette, UV + r * vec2(.133, -.397)).a;
		sum += texture(silhouette, UV - r * vec2(.133, -.397)).a;
		sum += texture(silhouette, UV + r * vec2(.811, -.081)).a;
		sum += texture(silhouette, UV - r * vec2(.811, -.081)).a;
		sum += texture(silhouette, UV + r * vec2(.081, .811)).a;
		sum += texture(silhouette, UV - r * vec2(.081, .811)).a;
		sum += texture(silhouette, UV + r * vec2(.527, -.649)).a;
		sum += texture(silhouette, UV - r * vec2(.527, -.649)).a;
		sum += texture(silhouette, UV + r * vec2(.649, .527)).a;
		sum += texture(silhouette, UV - r * vec2(.649, .527)).a;
		coverage = sum / 14.;
	}
	float shade = ar ? ground_light(point) : 1.;
	ALBEDO = ar ? vec3(.022, .025, .032) : vec3(.011, .018, .046);
	ALPHA = density * coverage * shade * shade;
}

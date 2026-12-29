shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://wear.gdshaderinc"

// The stage maps the projected floor coordinates to XY and -height to Z.
// A transparent clear gives zero coverage even in holes between the fins.
varying float height;
void vertex() {
	VERTEX = crushed(VERTEX);
	flex_lead(VERTEX,NORMAL,UV);
	height = clamp(-(MODEL_MATRIX * vec4(VERTEX, 1.)).z * .2, 0., 1.);
}
void fragment() {
	ALBEDO = vec3(height, 0., 0.);
}

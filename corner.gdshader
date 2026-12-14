shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
uniform bool partner = false;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = max(fwidth(r), .008);
	float ring = 1.0 - smoothstep(.023, .023 + edge, abs(r - .82));
	float window = smoothstep(.09, .09 + edge, abs(p.y));
	float tick = abs(p.x);
	if (partner) { tick = abs(tick - .085); }
	float pip = 1.0 - smoothstep(.051, .051 + edge, length(vec2(tick, abs(p.y) - .94)));
	ALBEDO = tint.rgb;
	ALPHA = max(pip, ring * window * .78);
}

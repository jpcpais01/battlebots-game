shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform samplerExternalOES camera_feed : filter_linear, repeat_disable;
uniform vec2 corner;
uniform vec2 across;
uniform vec2 down;
varying vec2 feed_uv;

void vertex() {
	// Full-screen far plane in Godot's reversed-Z clip space.
	POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR + 0.000001, 1.);
	// Godot GLES renders to a vertically flipped target. With POSITION
	// overridden, clip y = -1 maps to the top of the displayed image.
	vec2 uv = VERTEX.xy * .5 + .5;
	feed_uv = corner + across * uv.x + down * uv.y;
}

void fragment() {
	ALBEDO = texture(camera_feed, feed_uv).rgb;
}

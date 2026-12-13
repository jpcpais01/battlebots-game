// Floor coordinates in the fight's anchor space. The two channels hold
// consecutive observations, so the shadow receiver and armor fade together.
global uniform sampler2D room_map : filter_linear, repeat_disable;
global uniform vec4 room_beam;

float ground_light(vec2 point) {
	vec2 uv = point / 12. + .5;
	vec2 pair = texture(room_map, uv).rg;
	float edge = 1. - smoothstep(5.25, 5.875, max(abs(point.x), abs(point.y)));
	return mix(1., mix(pair.r, pair.g, room_beam.z), room_beam.w * edge);
}

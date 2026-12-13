// Floor probes in anchor space, ordered by x then z. Interpolate through
// the central seams too. No fragment texture reads or camera-space drift.
global uniform mat4 room_field;
global uniform mat4 room_east;
global uniform mat4 room_south;
global uniform mat4 room_corner;

vec4 probe_weights(float p) {
	return max(vec4(0.), 1. - abs(p - vec4(0., 1., 2., 3.)));
}

float ground_light(vec2 point) {
	vec2 p = clamp(point + 3.5, vec2(0.), vec2(7.));
	vec4 west = probe_weights(p.x);
	vec4 east = probe_weights(p.x - 4.);
	return dot(probe_weights(p.y), room_field * west + room_east * east)
		+ dot(probe_weights(p.y - 4.), room_south * west + room_corner * east);
}

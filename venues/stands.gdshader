shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D seats : filter_linear,repeat_disable;
uniform bool fine;
uniform float defocus = 1.;

void vertex() {
	POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR + .000001, 1.);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float tier = smoothstep(.34,.95,1.-uv.y);
	float blur = defocus * mix(.91,1.43,tier);
	vec2 d = vec2(blur*(VIEWPORT_SIZE.y/720.))/VIEWPORT_SIZE;
	vec3 center = texture(seats,uv).rgb;
	vec3 ring = texture(seats,uv+d*vec2(.91,.42)).rgb + texture(seats,uv-d*vec2(.91,.42)).rgb;
	ring += texture(seats,uv+d*vec2(.42,-.91)).rgb + texture(seats,uv-d*vec2(.42,-.91)).rgb;
	vec3 light = center*.2 + ring*.2;
	if(fine) {
		vec3 rim = texture(seats,uv+d*vec2(1.74,-.34)).rgb + texture(seats,uv-d*vec2(1.74,-.34)).rgb;
		rim += texture(seats,uv+d*vec2(.34,1.74)).rgb + texture(seats,uv-d*vec2(.34,1.74)).rgb;
		light = mix(light,rim*.25,.217);
	}
	// Seat rows recede into the roof. Keep warm skin tones and let
	// specular fixtures hold their brightness without a hard white clip.
	float bright = max(light.r,max(light.g,light.b));
	vec3 room = light * vec3(.922,.948,.999) * (1.-.134*tier);
	room *= 1.-.14*smoothstep(.22,.62,bright);
	ALBEDO = room + vec3(.004,.008,.014) * (.62 + .38 * tier);
}

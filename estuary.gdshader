shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D city : source_color, filter_linear_mipmap, repeat_disable;
uniform float time;
void fragment() {
	vec2 uv = UV;
	// Only the two stretches of water move. Keep the bridge deck and
	// the waterfront lights fixed during even the tightest dolly shot.
	float reach = smoothstep(.703, .732, uv.y) * (1.-smoothstep(.733,.743,uv.y))
			+ smoothstep(.756,.84,uv.y);
	float ripple = sin(uv.y*917.+time*1.6)+.47*sin(uv.y*1255.-time*2.7+uv.x*181.);
	uv.x += .0016 * reach * ripple;
	vec3 c = texture(city, uv).rgb;
	// Pale reflected haze separates the far bank from nearer machinery.
	c = mix(c, vec3(.50,.595,.64), .13*smoothstep(.35,.68,uv.y)*(1.-smoothstep(.67,.73,uv.y)));
	ALBEDO = c;
}

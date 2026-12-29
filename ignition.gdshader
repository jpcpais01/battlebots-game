shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

// One instanced quad batch for all active drives. Narrow components have
// their own light spill so the core remains legible on a phone without a
// full-screen bloom pass or a second copy of every particle.
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
varying vec4 profile;

void vertex() {
	profile = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float u = UV.y;
	float x = abs(p.x);
	float r2 = dot(p,p);
	float amount;
	float heat;
	vec3 tint = COLOR.rgb;
	if (profile.x < .1) {
		// Incandescent chip with a short, cooling tail.
		float width = max(.13, 1. - u * .88);
		float core = max(0., 1. - x / width);
		float spark = (1. - smoothstep(.015,.39,u)) * core;
		float tail = core * core * (1.-u);
		amount = (spark + tail * .86) * smoothstep(0.,.17,u);
		heat = .86 * spark + .46 * tail;
	} else if (profile.x < .3) {
		// Electric filament. The steep center carries the hot wire
		// and the broad skirt catches its light in the surrounding air.
		float corona = 1. - smoothstep(.0,.97,x);
		float filament = 1. - smoothstep(.027,.184,x);
		amount = .39 * corona * corona + .96 * filament;
		heat = .89 * filament;
	} else if (profile.x < .5) {
		// Optical flare at the emitter. Fade to zero at all edges.
		float glow = max(0.,1. - r2);
		float throat = glow / (1. + 126. * r2);
		float spike = profile.w * glow * glow / (1. + 934. * p.y*p.y);
		amount = .25 * glow * glow + 1.09 * throat + .35 * spike;
		heat = .93 * throat + .66 * spike;
	} else if (profile.x < .7) {
		// Dense throat, expanding turbulent skirt and a train of
		// shock cells in the exhaust. UV.y runs from nozzle to tip.
		vec2 noise = texture(detail, vec2(p.x*.31+profile.y, u*.82-profile.z)).rg;
		float flow = u + .068 * (noise.g-.5);
		float column = abs(p.x + u * .25 * (noise.r - .5));
		float cells = sin(flow*29. - profile.z*6.283);
		float envelope = max(.12, mix(.32,.68,u)+noise.g*.24+cells*.046);
		float radius = clamp(1.-column/envelope,0.,1.);
		float jet = 1. - smoothstep(.09,.94,flow+.17*(noise.r-.5));
		float edge = max(0.,1.-x*x);
		float hot = jet*radius*radius*(1.93+.37*cells);
		heat = .21*jet+.84*hot;
		amount = (hot+.39*edge*edge*jet+.34*radius*noise.g)*(1.-smoothstep(.04,1.,u));
	} else if (profile.x < .9) {
		// Tangent of a real moving edge. The two sides of the wake
		// have different densities as the pressure front rolls over.
		float f = mix(profile.z,profile.w,u);
		vec2 gas = texture(detail,vec2(p.x*.44+profile.y, .29*f+profile.y)).rg;
		float edge = abs(p.x+.16*(gas.r-.5));
		float sheet = max(0.,1.-edge*edge);
		float lip = 1.-smoothstep(.0,.103,abs(edge-.62-.18*(gas.g-.5)));
		float filament = 1.-smoothstep(.025,.16,edge);
		amount = (sheet*sheet*(.61*gas.r+.14)+.49*lip+.76*filament)*f;
		heat = .28*lip+.57*filament;
	} else {
		// Pressure release, a thin column turning to turbulent vapor.
		vec2 noise = texture(detail, vec2(p.x*.57+profile.y, u*.94-profile.z)).rg;
		float spread = .12+.65*u;
		float column = abs(p.x + u * .31 * (noise.r - .5));
		float radius = clamp(1.-column/(spread+.25*noise.g),0.,1.);
		float vent = (1.-smoothstep(.0,.49,u))*radius*radius;
		amount = .92*vent+.86*radius*noise.r*(1.-smoothstep(.22,.96,u));
		heat = .53*vent;
	}
	ALBEDO = mix(tint, vec3(1.,.98,.93), clamp(heat,0.,1.));
	ALPHA = COLOR.a * min(1.,amount);
}

shader_type spatial;
render_mode unshaded, cull_disabled;

// The face is drawn directly on the curved display, in its local XY plane.
// x = open eyes, y = gaze, z = flinch, w = checking a downed fighter.
uniform vec4 expression = vec4(1.,0.,0.,0.);
uniform float smile = 0.;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xy;
	float aa = max(fwidth(p.x), .001);
	vec2 q = p - vec2(expression.y, .008);
	q.x = abs(q.x) - .084;
	float curve = mix(.0, .027, smile);
	q.y -= curve - curve * pow(clamp(q.x / .033,-1.,1.),2.);
	q.y = abs(q.y);
	float half_height = .034 * expression.x * (1.-smile);
	float eye = length(vec2(q.x, max(0.,q.y-half_height))) - .022;
	float line = length(vec2(max(0.,abs(q.x)-.022),q.y)) - .011;
	eye = mix(line,eye,expression.x*(1.-smile));
	float squint = length(vec2(q.x - .76*q.y + .012,max(0.,q.y-.035))) - .011;
	eye = mix(eye,squint,expression.z);
	float cheek = length(vec2(max(0.,abs(q.x-.049)-.012),q.y-.051)) - .007;
	float mouth = abs(length(p - vec2(0.,-.013)) - .022) - .006;
	mouth = max(mouth,p.y+.022);
	float glow = min(eye,mouth);
	float rim = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.);
	vec3 tint = mix(vec3(.12,1.,.98),vec3(1.,.62,.085),max(expression.z,expression.w));
	vec3 c = vec3(.009,.021,.051) + rim*vec3(.17,.28,.39);
	c += vec3(.047,.075,.106)*smoothstep(.015,.102,p.y);
	c += tint * (.26*exp(-max(0.,glow)*87.) + (1.-smoothstep(-aa,aa,glow)));
	c += vec3(1.,.28,.13)*(1.-smoothstep(-aa,aa,cheek))*step(p.y,0.);
	ALBEDO = c;
}

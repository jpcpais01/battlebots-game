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
	// A soft rectangular lens. Narrow the display slightly during a
	// count and ease the outer corners down for the welcome.
	vec2 q = p - vec2(expression.y, .012);
	q.x = abs(q.x) - .083;
	q.y -= q.x * mix(.14, -.08, smile);
	float open = expression.x * (1. - .20 * expression.w);
	vec2 size = vec2(.032, .009 + .025 * open);
	float radius = min(size.y, .014);
	vec2 edge = abs(q) - size + radius;
	float eye = length(max(edge, vec2(0.))) + min(max(edge.x,edge.y),0.) - radius;
	float squint = length(vec2(q.x - .66*abs(q.y) + .008,max(0.,abs(q.y)-.029))) - .011;
	eye = mix(eye,squint,expression.z);
	// The dash only lifts into a smile at the walkout and escort.
	float lip = clamp(p.x / .032,-1.,1.);
	float mouth = length(vec2(p.x - lip*.032, p.y + .039 - .014*smile*lip*lip)) - .006;
	float glow = min(eye,mouth);
	float rim = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.);
	vec3 tint = mix(vec3(.20,.87,1.),vec3(1.,.62,.085),max(expression.z,expression.w));
	vec3 c = vec3(.009,.021,.051) + rim*vec3(.17,.28,.39);
	c += vec3(.047,.075,.106)*smoothstep(.015,.102,p.y);
	c += tint * (.20*exp(-max(0.,glow)*87.) + (1.-smoothstep(-aa,aa,glow)));
	ALBEDO = c;
}

// Three local impressions per damaged assembly. The tangent follows the
// relative slip velocity at the instant of contact. Its w is the shear ratio.
uniform sampler2D wear_map : filter_linear_mipmap,repeat_disable;
uniform vec4 dent;
uniform vec4 axis_grade;
uniform vec4 shear;
uniform vec4 prior_dent;
uniform vec4 prior_axis;
uniform vec4 prior_shear;
uniform vec4 deep_dent;
uniform vec4 deep_axis;
uniform vec4 deep_shear;
uniform float residual_heat;

// A pressed sheet pulls inward, then turns back out into a rolled rim.
// Measure the radius across the drag direction more narrowly than along
// it. Keep depth separate so sliding hits still carry the layers beneath.
vec4 footprint_at(vec3 p, vec4 hit, vec4 face, vec4 drag) {
	vec3 q=(p-hit.xyz)/hit.w;
	vec3 across=cross(face.xyz,drag.xyz);
	float scale=1.09+1.23*drag.w;
	vec3 gradient=q+across*(dot(q,across)*(scale*scale-1.));
	return vec4(gradient,max(0.,1.-dot(gradient,q)));
}

vec3 press(vec3 p, vec4 hit, vec4 face, vec4 drag) {
	float t=footprint_at(p,hit,face,drag).w;
	float depth=hit.w*.49*face.w*(1.-drag.w*.66);
	return face.xyz*(depth*t*t*(2.25*t-1.25));
}

// Shared by the armor and its shadow caster. Limit a stack of strikes
// at one point before it can pull through the back of a narrow limb.
vec3 crushed(vec3 p) {
	if(dent.w<=0.) return p;
	vec3 crush=press(p,dent,axis_grade,shear);
	if(prior_dent.w>0.) crush+=press(p,prior_dent,prior_axis,prior_shear);
	if(deep_dent.w>0.) crush+=press(p,deep_dent,deep_axis,deep_shear);
	return p-crush*min(1.,.108*inversesqrt(max(.000001,dot(crush,crush))));
}

// Derivative of the same rolled section. Even broad, low-polygon plates
// reflect the moving key across the full depression between vertices.
vec3 buckle(vec3 p, vec4 hit, vec4 face, vec4 drag) {
	vec4 section=footprint_at(p,hit,face,drag);
	float slope=.98*face.w*(1.-drag.w*.66)*section.w*(6.75*section.w-2.5);
	return section.xyz*slope;
}

vec3 scuff(vec3 coat, vec3 point, vec4 hit, vec4 face, vec4 drag, vec3 shine, float key, float heat, float brittle) {
	vec3 delta=(point-hit.xyz)/hit.w;
	float depth=dot(delta,face.xyz);
	vec2 local=vec2(dot(delta,drag.xyz),dot(delta,cross(face.xyz,drag.xyz)));
	local.y*=1.09+drag.w*1.23;
	float radius=length(vec3(local,depth*1.26));
	vec3 mask=texture(wear_map,local*.44+.5).rgb;
	// Antialias the fine striations before diverging at the edge.
	float pixel=min(.3,fwidth(local.y)*4.5);
	if(radius>=1.1) return coat;

	float cloud=mask.r-.475;
	float grit=mask.g-.5;
	float rough=radius+cloud*.51+grit*.49;
	float weight=face.w;
	float deep=smoothstep(.22,.91,weight);
	float falloff=1.-smoothstep(.72,1.1,radius);
	// A dragged edge skips across the enamel. Separate the dark trough
	// of each score from its burnished, light-catching edge.
	float track=local.y*4.5+cloud*.43+grit*.22;
	float rake=fract(track)-.5;
	float skips=smoothstep(-.16,.19,grit+.26*cloud-.07*local.x);
	float scoring=falloff*skips*(.24+.76*drag.w);
	float groove=1.-smoothstep(.034,.12+pixel,abs(rake));
	float shaving=1.-smoothstep(.015,.092+pixel,abs(rake-.117));
	float crack=mask.b*falloff*(.11+deep*.74+brittle*.53);
	float limit=.24+.39*weight;
	float exposed=1.-smoothstep(limit-.095,limit+.02,rough);
	float primer=1.-smoothstep(limit+.03,limit+.116,rough);
	float bevel=smoothstep(limit-.128,limit-.014,rough)*primer;
	float chip=smoothstep(.104,.216,grit+cloud*.23)*falloff;
	float bowl=1.-smoothstep(.04,.67,radius+cloud*.13);
	float curb=1.-smoothstep(.018,.138,abs(rough-.765));
	// Reflections follow the folded plate. Dark heat staining remains
	// around the bare metal after the orange edges have cooled.
	vec3 sky=min(shine,vec3(2.1));
	vec3 steel=vec3(.438,.468,.501)*(.51+key*.69+grit*.83)+sky*.25;
	vec3 bright=vec3(.62,.705,.79)*(.45+.63*key)+sky*.31;
	float lip=clamp(.49-local.y*.82+local.x*.63,.07,1.);
	coat*=1.-falloff*(.095+weight*.39+cloud*.21);
	coat+=bright*curb*deep*lip*.55;
	coat=mix(coat,vec3(.126,.106,.094),primer*falloff*.92);
	coat=mix(coat,steel,clamp((exposed+chip*.86)*falloff,0.,1.));
	coat*=1.-bowl*(.26+.61*weight);
	coat+=bright*lip*(bevel*.95+chip*.63);
	coat*=1.-scoring*groove*.91;
	coat+=bright*scoring*shaving*1.31;
	float split=clamp(crack*1.59+deep*(1.-smoothstep(.04,.325,rough)),0.,1.);
	coat=mix(coat,vec3(.013,.018,.026)+vec3(.061,.039,.025)*mask.g,split);
	coat+=heat*vec3(1.,.19,.024)*(crack*1.34+bevel*.59+chip*.36);
	return coat;
}

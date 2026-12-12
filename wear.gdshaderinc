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

vec3 press(vec3 p, vec4 hit, vec4 face, vec4 drag) {
	vec3 q=(p-hit.xyz)/hit.w;
	float along=dot(q,drag.xyz);
	float scale=1.+drag.w*1.65;
	q+=(q-drag.xyz*along)*(scale-1.);
	float t=max(0.,1.-dot(q,q));
	return face.xyz*(t*t*hit.w*.24*face.w*(1.-drag.w*.72));
}

// Recover curvature below the mesh resolution. The derivative of the
// anisotropic depression changes the reflected strip lights at its rim.
vec3 buckle(vec3 p, vec4 hit, vec4 face, vec4 drag) {
	vec3 q=(p-hit.xyz)/hit.w;
	vec3 along=drag.xyz*dot(q,drag.xyz);
	float scale=1.+drag.w*1.65;
	vec3 normal=along+(q-along)*scale*scale;
	return normal*max(0.,1.-dot(normal,q))*(.96*face.w*(1.-drag.w*.72));
}

vec3 scuff(vec3 coat, vec3 point, vec4 hit, vec4 face, vec4 drag, vec3 shine, float key, float heat, float brittle) {
	vec3 delta=(point-hit.xyz)/hit.w;
	float depth=dot(delta,face.xyz);
	vec2 local=vec2(dot(delta,drag.xyz),dot(delta,cross(face.xyz,drag.xyz)));
	local.y*=1.+drag.w*1.65;
	float weight=face.w;
	float radius=length(vec3(local,depth*1.48));
	vec3 mask=texture(wear_map,local*.44+.5).rgb;
	// Sample before diverging to preserve mip derivatives at the boundary.
	if(radius>=1.08) return coat;
	float cloud=mask.r-.5;
	float grit=mask.g-.5;
	float rough=radius+cloud*.39+grit*.68;
	float deep=smoothstep(.22,.84,weight);
	float falloff=1.-smoothstep(.59,1.08,radius);
	// A dragged edge skips across the enamel. Hairlines branch farther
	// across ceramic, visor glass and brittle finishes.
	float track=local.y*6.+cloud*.28+grit*.35;
	float lines=1.-smoothstep(.026,.154,abs(fract(track)-.5));
	float skid=lines*falloff*smoothstep(-.16,.22,grit+.18*cloud)*(.28+.72*drag.w);
	float crack=mask.b*falloff*(.08+deep*.75+brittle*.41);
	float coat_loss=.17+.37*weight;
	float exposed=1.-smoothstep(coat_loss-.13,coat_loss+.045,rough);
	float primer=1.-smoothstep(coat_loss+.015,coat_loss+.126,rough);
	float bowl=1.-smoothstep(.035,.46,radius+cloud*.2);
	float fold=smoothstep(.29,.55,radius)*(1.-smoothstep(.55,.72,radius));
	float chip=smoothstep(.06,.17,grit)*falloff;
	vec3 steel=vec3(.39,.424,.45)*(.56+key*.52+grit*.93)+min(shine,vec3(2.))*.19;
	float lip=clamp(.46-local.y*.93+local.x*.69,.03,1.);
	coat*=1.-falloff*(.12+weight*.4+cloud*.18);
	coat=mix(coat,vec3(.13,.116,.107),primer*falloff*.83);
	coat=mix(coat,steel,clamp((exposed+chip*.67)*falloff+skid,0.,1.));
	coat*=1.-bowl*(.26+.66*weight);
	coat+=vec3(.48,.57,.65)*lip*(fold*primer+chip*.6+skid*.73);
	float split=clamp(crack*1.53+deep*(1.-smoothstep(.04,.31,rough)),0.,1.);
	coat=mix(coat,vec3(.012,.017,.024)+vec3(.09,.044,.019)*mask.g,split);
	coat+=heat*vec3(1.,.207,.024)*(crack*1.41+fold*exposed*.58+chip*.31);
	return coat;
}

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
// 0 compression, 1 arc pitting, 2 thermal blistering, 3 cutting edge.
// Each mark keeps its process when a newer contact crosses it.
uniform vec3 scar_modes;
uniform mat4 leads;

// Negative panel codes belong to the four cut leads of a severed
// socket. Bend from the clamp and rotate the ferrule as a rigid piece.
vec3 swivel(vec4 q, vec3 r) {
	return r + 2. * cross(q.xyz, cross(q.xyz, r) + q.w * r);
}

void flex_lead(inout vec3 p, inout vec3 n, vec2 tag) {
	if(tag.x >= -.5) return;
	vec3 anchor=vec3(tag.y,-.03,.44);
	float load=smoothstep(.35,1.19,p.z);
	vec4 q=normalize(mix(vec4(0.,0.,0.,1.),leads[int(-tag.x-.5)],load));
	p=anchor+swivel(q,p-anchor);
	n=swivel(q,n);
}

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

vec3 press(vec3 p, vec4 hit, vec4 face, vec4 drag, float mode) {
	if(mode==2.) return vec3(0.);
	float t=footprint_at(p,hit,face,drag).w;
	// A broad compressed seat, steep fold and a narrow outward lip. A
	// glancing blow pulls the top sheet a few mm in the skid direction.
	float depth=hit.w*.422*face.w*(1.-drag.w*.61);
	vec3 push=face.xyz-drag.xyz*(.267*drag.w);
	return push*(depth*t*t*(t*(9.-5.2*t)-2.8));
}

// Shared by the armor and its shadow caster. Limit a stack of strikes
// at one point before it can pull through the back of a narrow limb.
vec3 crushed(vec3 p) {
	if(dent.w<=0.) return p;
	vec3 crush=press(p,dent,axis_grade,shear,scar_modes.x);
	if(prior_dent.w>0.) crush+=press(p,prior_dent,prior_axis,prior_shear,scar_modes.y);
	if(deep_dent.w>0.) crush+=press(p,deep_dent,deep_axis,deep_shear,scar_modes.z);
	return p-crush*min(1.,.108*inversesqrt(max(.000001,dot(crush,crush))));
}

// Derivative of the same rolled section. Even broad, low-polygon plates
// reflect the moving key across the full depression between vertices.
vec3 buckle(vec3 p, vec4 hit, vec4 face, vec4 drag, float mode) {
	if(mode==2.) return vec3(0.);
	vec4 section=footprint_at(p,hit,face,drag);
	float t=section.w;
	float slope=.844*face.w*(1.-drag.w*.61)*t*(t*(27.-20.8*t)-5.6);
	return section.xyz*slope;
}

vec3 scuff(vec3 coat, vec3 point, vec4 hit, vec4 face, vec4 drag, vec3 shine, float key, float heat, float brittle, float mode) {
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
	float rough=radius+cloud*.46+grit*.39;
	float weight=face.w;
	float deep=smoothstep(.22,.91,weight);
	float falloff=1.-smoothstep(.72,1.1,radius);
	if(mode==2.){
		// Flame follows the oxidized surface. No impact bowl. Temper
		// colors emerge behind the cooling front and remain on the part.
		float burn=1.-smoothstep(.24,1.,rough+.11*local.x);
		vec3 oxide=mix(vec3(.44,.237,.108),vec3(.113,.148,.272),smoothstep(.026,.29,burn));
		float ash=smoothstep(.346,.75,burn);
		vec3 charred=mix(oxide,vec3(.049,.046,.048),ash)*(.68+.31*key+grit);
		float crust=smoothstep(.052,.19,grit+.18*cloud);
		float hot=heat*heat*(.87+.34*weight);
		float edge=smoothstep(.15,.83,burn+grit*.49);
		float lava=hot*(edge*(.57+1.03*crust)+mask.b*.74);
		charred+=min(shine,vec3(1.3))*(.21-.164*ash+.108*crust);
		coat=mix(coat,charred,falloff*smoothstep(.008,.22,burn)*.936);
		coat+=vec3(1.,.181,.021)*lava + vec3(.14,.46,.104)*max(0.,lava-.61);
		return coat;
	}
	// A dragged edge skips across the enamel. Separate the dark trough
	// of each score from its burnished, light-catching edge.
	float track=local.y*3.88+cloud*.29+grit*.14;
	float rake=fract(track)-.5;
	float skips=smoothstep(-.14,.18,grit+.22*cloud-.071*local.x);
	float scoring=falloff*skips*(.14+.79*drag.w)*(.53+.47*deep)*(1.-pixel*2.);
	float groove=1.-smoothstep(.034,.12+pixel,abs(rake));
	float shaving=1.-smoothstep(.015,.092+pixel,abs(rake-.117));
	float crack=mask.b*falloff*(.04+deep*.69+brittle*.55);
	float limit=.173+.387*weight;
	float exposed=1.-smoothstep(limit-.095,limit+.02,rough);
	float primer=1.-smoothstep(limit+.03,limit+.116,rough);
	float bevel=smoothstep(limit-.128,limit-.014,rough)*primer;
	float chip=smoothstep(.108,.214,grit+cloud*.16)*falloff;
	float bowl=1.-smoothstep(.04,.67,radius+cloud*.13);
	float curb=1.-smoothstep(.018,.138,abs(rough-.765));
	// Reflections follow the folded plate. Dark heat staining remains
	// around the bare metal after the orange edges have cooled.
	vec3 sky=min(shine,vec3(1.6));
	vec3 steel=vec3(.29,.326,.379)*(.55+key*.48+grit*.53)+sky*.25;
	vec3 bright=vec3(.58,.627,.68)*(.36+.51*key)+sky*.29;
	float lip=clamp(.56-local.y*.6+local.x*.48,.18,1.);
	float haze=falloff*(.046+weight*.365+cloud*.16);
	coat=mix(coat,coat*vec3(.21,.174,.15)+vec3(.025,.018,.019),haze);
	coat+=bright*curb*deep*lip*.29;
	coat=mix(coat,vec3(.106,.09,.078),primer*falloff*.9);
	coat=mix(coat,steel,clamp((exposed+chip*.59)*falloff,0.,1.));
	coat*=1.-bowl*(.198+.62*weight);
	coat+=bright*lip*(bevel*.92+chip*.24);
	coat*=1.-scoring*groove*.82;
	coat+=bright*scoring*shaving*.97;
	float split=clamp(crack*1.27+deep*(1.-smoothstep(.026,.237,rough)),0.,1.);
	vec3 dark=vec3(.022,.024,.029)+vec3(.041,.032,.026)*mask.g;
	coat=mix(coat,dark,split);
	if(mode==3.){
		// Twin burnished ridges on a cut, running with blade travel.
		float slash=abs(local.y-.046*cloud-.11*local.x*local.x);
		float edge=1.-smoothstep(.063,.153+pixel*.41,slash);
		float trench=1.-smoothstep(.008,.082+pixel*.27,slash);
		float stroke=falloff*smoothstep(.0,.48,weight);
		coat+=bright*edge*stroke;
		coat=mix(coat,dark,trench*stroke);
		crack+=edge*stroke;
	}
	if(mode==1.){
		float pit=mask.b*falloff;
		coat=mix(coat,dark,falloff*.427);
		coat+=vec3(.12,.67,1.)*heat*heat*(pit*1.6+.43*chip);
	}else{
		coat+=heat*heat*vec3(1.,.176,.021)*(crack*1.43+bevel*.64+chip*.33);
	}
	return coat;
}

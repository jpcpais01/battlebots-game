// Contact in the mesh's own space so damage stays fixed during animation.
uniform sampler2D wear_map : filter_linear_mipmap,repeat_disable;
uniform vec4 dent;
uniform vec4 axis_grade;
uniform vec4 prior_dent;
uniform vec4 prior_axis;
uniform float residual_heat;

vec3 scuff(vec3 coat, vec3 point, vec4 hit, vec4 face, vec3 shine, float key, float heat) {
	vec3 delta=(point-hit.xyz)/hit.w;
	float depth=dot(delta,face.xyz);
	vec3 u=normalize(cross(abs(face.y)>.9?vec3(1.,0.,0.):vec3(0.,1.,0.),face.xyz));
	vec2 local=vec2(dot(delta,u),dot(delta,cross(face.xyz,u)));
	float weight=face.w;
	// Shear the mask according to the point of contact. Fine grazes strip
	// paint in parallel lines. A large impact pits and splits the metal.
	local.y+=local.x*clamp(hit.x*2.7+hit.y*1.6,-.64,.64);
	local.y*=1.53-.47*weight;
	float radius=length(vec3(local,depth*1.35));
	vec3 mask=texture(wear_map,local*.46+.5).rgb;
	float rough=radius+(mask.g-.5)*.51+(mask.r-.5)*.68;
	float deep=smoothstep(.22,.74,weight);
	float falloff=1.-smoothstep(.59,1.,radius);
	float split=mask.b*falloff*deep;
	float gouge=abs(local.y-.23*local.x+(mask.g-.5)*.076);
	float score=1.-smoothstep(.009,.051,min(gouge,abs(gouge-.139)));
	float scraped=(1.-smoothstep(.32,.68,rough))*falloff;
	float cavity=(1.-smoothstep(.18,.42,rough))*deep;
	// The rolled lip catches light opposite the scorched interior.
	float ridge=smoothstep(.26,.41,rough)*scraped;
	float lip=clamp(.63-local.y*.96+local.x*.63,.08,1.);
	vec3 steel=vec3(.27,.302,.35)*(.29+key*.42+mask.g*.7)+shine*.19;
	vec3 carbon=vec3(.021,.023,.032)+vec3(.138,.061,.033)*smoothstep(.13,.41,rough)*mask.g;
	coat*=1.-falloff*(.17+.59*weight);
	coat=mix(coat,steel,clamp(scraped*(.61+.56*deep)+score*falloff,0.,1.));
	coat+=vec3(.69,.74,.79)*(ridge*lip*smoothstep(.29,.63,mask.g)+score*falloff*.46);
	coat=mix(coat,carbon,clamp(cavity+split*1.26,0.,1.));
	coat+=heat*vec3(1.,.26,.039)*(split*1.4+ridge*1.18)*smoothstep(.27,.56,mask.g);
	return coat;
}

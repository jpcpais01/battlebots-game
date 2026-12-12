shader_type spatial;
render_mode unshaded, cull_disabled;

// Square-root encoded radiance. An octahedral lookup replaces a live probe.
uniform sampler2D studio : filter_linear_mipmap,repeat_disable;
uniform vec4 flash; // world position and intensity
uniform vec3 flash_color;
#include "res://wear.gdshaderinc"
varying vec3 wp;
varying vec3 lp;
varying vec3 wn;

global uniform mat4 fighter_a;
global uniform mat4 fighter_b;
varying float visibility;
const vec3 KEY=vec3(-.396,.867,.301);

// Project the head, torso and gloves along the same key as the deck
// shadows. Penumbra grows with separation. A zero radius disables a hand.
float shadow(vec3 p,vec4 sphere){
	vec3 d=sphere.xyz-p;
	float h=dot(d,KEY);
	vec3 offset=d-KEY*h;
	float width=sphere.w+.39*max(0.,h);
	float axial=clamp((h-.008)*8.,0.,1.);
	float lateral=max(0.,1.-dot(offset,offset)/(.0001+width*width));
	return axial*lateral*sphere.w/(.001+sphere.w+.29*max(0.,h));
}

float shade(vec3 p,mat4 body){
	float core=max(shadow(p,body[0]),shadow(p,body[1]));
	float guard=max(shadow(p,body[2]),shadow(p,body[3]));
	return max(core,guard);
}

void vertex(){
	lp=VERTEX;
	if(dent.w>0.){
		vec3 crush=press(lp,dent,axis_grade,shear);
		if(prior_dent.w>0.) crush+=press(lp,prior_dent,prior_axis,prior_shear);
		if(deep_dent.w>0.) crush+=press(lp,deep_dent,deep_axis,deep_shear);
		VERTEX-=crush*min(1.,.065/max(.001,length(crush)));
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=MODEL_NORMAL_MATRIX*NORMAL;
	visibility=1.;
	if(fighter_a[0].w>0.) visibility-=.91*shade(wp,fighter_a);
	if(fighter_b[0].w>0.) visibility=min(visibility,1.-.91*shade(wp,fighter_b));
}

vec3 environment(vec3 d, float blur){
	d/=dot(abs(d),vec3(1.));
	vec2 uv=d.y<0. ? (1.-abs(d.zx))*sign(d.xz) : d.xz;
	vec3 enc=textureLod(studio,uv*.5+.5,blur).rgb;
	return enc*enc*8.;
}

void fragment(){
	vec3 n=normalize(wn);
	if(dent.w>0.){
		vec3 slope=buckle(lp,dent,axis_grade,shear)*dot(n,mat3(MODEL_MATRIX)*axis_grade.xyz);
		if(prior_dent.w>0.) slope+=buckle(lp,prior_dent,prior_axis,prior_shear)*dot(n,mat3(MODEL_MATRIX)*prior_axis.xyz);
		if(deep_dent.w>0.) slope+=buckle(lp,deep_dent,deep_axis,deep_shear)*dot(n,mat3(MODEL_MATRIX)*deep_axis.xyz);
		n=normalize(n-MODEL_NORMAL_MATRIX*slope);
	}
	vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
	n*=dot(n,v)<0. ? -1. : 1.;
	vec3 r=reflect(-v,n);
	float facing=clamp(dot(n,v),0.,1.);
	float fresnel=1.-facing;
	fresnel*=fresnel;
	fresnel*=fresnel;
	// The paint code travels with the part. It survives color changes,
	// mirrored limbs, detached assemblies and the replay's damage cursor.
	float bare=step(.49,COLOR.a);
	float paint=step(.14,COLOR.a)-bare;
	float glass=step(.73,COLOR.a);
	float ceramic=step(.35,COLOR.a)-bare;
	float cast=bare-step(.55,COLOR.a);
	float indigo=step(.64,COLOR.a)-glass;
	float slate=step(.05,COLOR.a)-step(.14,COLOR.a);
	float powder=step(.18,COLOR.a)-step(.22,COLOR.a);
	float pearl=step(.22,COLOR.a)-step(.26,COLOR.a)+ceramic;
	float matte=step(.26,COLOR.a)-step(.30,COLOR.a)+slate;
	float anodized=step(.30,COLOR.a)-step(.35,COLOR.a)+indigo;

	// Keep the studio's strip lights crisp on turned metal. The rougher
	// finishes integrate a wider bank of lights through the same mip chain.
	float rough=3.12-1.01*paint-1.51*bare-.42*glass+.91*cast
			+.45*powder+1.19*matte-.96*pearl-.65*anodized;
	vec3 spec=environment(r,rough);
	float key=max(0.,dot(n,KEY))*visibility;
	float soft=max(0.,dot(n,vec3(.85,.38,.35)));
	float edge=max(0.,dot(n,vec3(.48,.65,-.59)));
	float amber=max(0.,dot(n,vec3(-.81,.06,-.58)));
	vec3 illumination=vec3(.082,.106,.164)+vec3(1.,.93,.81)*key*1.18
			+vec3(.28,.42,.64)*soft*soft;
	vec3 albedo=COLOR.rgb;
	// Gloss falls away in the recesses. Brushed alloy takes its color
	// from the substrate while dielectric highlights stay neutral.
	vec3 c=albedo*albedo*illumination*(1.-bare*.62);
	vec3 f0=mix(vec3(.029+paint*.022+pearl*.036),albedo*albedo*.69+.029,bare);
	f0=mix(f0,vec3(.13,.186,.24),glass);
	f0+=anodized*vec3(.084,.032,.21)*(1.-facing);
	vec3 tint=mix(vec3(1.),albedo,paint*.53+cast*.41);
	c+=spec*mix(f0*tint,vec3(.69),fresnel)*(1.-matte*.49)*visibility;
	c+=edge*edge*edge*edge*vec3(.26,.62,.99)+fresnel*vec3(.09,.18,.34);
	c+=vec3(.82,.146,.021)*amber*amber*amber*amber*amber;
	// Broad overhead kicker keeps upper chamfers readable from either
	// side of a cut, especially on the low-gloss Bastion plates.
	float strip=smoothstep(.34,.89,r.y);
	c+=vec3(.61,.81,1.)*strip*strip*visibility*tint*(.092+.23*bare+.11*slate);
	// Machining marks on iron and compressed layers on slate. Suppress
	// frequencies that the projected surface can no longer resolve.
	float pitch=lp.y*71.+lp.z*8.;
	float lines=1.-smoothstep(.17,.46,fwidth(pitch));
	c*=1.+(cast*.19+slate*.11)*lines*(abs(fract(pitch)-.5)*4.-1.);
	c+=vec3(.035,.094,.16)*pearl*fresnel;
	c+=vec3(.051,.026,.185)*anodized*(1.-facing)*(1.-facing);
	c=sqrt(max(c,vec3(0.)));
	c*=.60+.40*smoothstep(-.04,.39,wp.y);
	c*=(.84+.18*smoothstep(-.21,.2,lp.y))*(.72+.28*visibility);
	c=mix(c,COLOR.rgb*1.42,step(.92,COLOR.a));
	if(dent.w>0.){
		float brittle=max(ceramic,glass);
		if(deep_dent.w>0.) c=scuff(c,lp,deep_dent,deep_axis,deep_shear,spec,key,0.,brittle);
		if(prior_dent.w>0.) c=scuff(c,lp,prior_dent,prior_axis,prior_shear,spec,key,0.,brittle);
		c=scuff(c,lp,dent,axis_grade,shear,spec,key,residual_heat,brittle);
	}
	vec3 delta=flash.xyz-wp;
	// Only the plates facing a nearby impact catch its strongest light.
	float range2=.14+dot(delta,delta);
	float incidence=max(0.,dot(delta,n))*inversesqrt(range2);
	c+=flash_color*(flash.w/(range2*range2))*(.048+.21*incidence);
	// Soft rolloff preserves contour highlights in the mobile LDR framebuffer.
	vec3 shoulder=max(c-.79,vec3(0));
	c=min(c,vec3(.79))+shoulder/(1.+shoulder*4.74);
	ALBEDO=c;
}

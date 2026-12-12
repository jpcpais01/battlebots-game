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

void vertex(){
	lp=VERTEX;
	if(dent.w>0.){
		vec3 rel=VERTEX-dent.xyz;
		float t=max(0.,1.-dot(rel,rel)/(dent.w*dent.w));
		VERTEX-=axis_grade.xyz*t*t*axis_grade.w*.042;
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=MODEL_NORMAL_MATRIX*NORMAL;
}

vec3 environment(vec3 d, float blur){
	d/=dot(abs(d),vec3(1.));
	vec2 uv=d.y<0. ? (1.-abs(d.zx))*sign(d.xz) : d.xz;
	vec3 enc=textureLod(studio,uv*.5+.5,blur).rgb;
	return enc*enc*8.;
}

void fragment(){
	vec3 n=normalize(wn);
	vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
	n*=dot(n,v)<0. ? -1. : 1.;
	vec3 r=reflect(-v,n);
	float facing=clamp(dot(n,v),0.,1.);
	float fresnel=1.-facing;
	fresnel*=fresnel;
	fresnel*=fresnel;
	// Vertex alpha describes the finish, independently of paint hue.
	float bare=step(.49,COLOR.a);
	float enamel=step(.18,COLOR.a)-bare;
	float glass=step(.73,COLOR.a);
	// Distinct factory finishes share the same reflection lookup.
	float ceramic=step(.35,COLOR.a)-bare;
	float cast=bare-step(.55,COLOR.a);
	float anodized=step(.64,COLOR.a)-glass;
	float matte=step(.05,COLOR.a)-step(.18,COLOR.a);
	float grain=fract(52.982*fract(dot(floor(lp*vec3(39.,425.,52.)),vec3(.06711,.005837,.011))));
	float rough=3.-enamel-bare-glass+matte+cast*.74-ceramic*.72-anodized*.86;
	vec3 spec=environment(r,rough);
	float key=max(0.,dot(n,vec3(-.44,.78,.45)));
	float soft=max(0.,dot(n,vec3(.85,.38,.35)));
	float edge=max(0.,dot(n,vec3(.48,.65,-.59)));
	float amber=max(0.,dot(n,vec3(-.81,.06,-.58)));
	vec3 illumination=vec3(.15,.18,.24)+vec3(1.,.945,.84)*key*1.07+vec3(.46,.61,.79)*soft*.83;
	vec3 albedo=COLOR.rgb;
	albedo*=1.+cast*(grain-.5)*.24;
	albedo+=anodized*vec3(.11,.053,.27)*(1.-facing);
	vec3 c=albedo*illumination*(1.-bare*.27);
	vec3 f0=mix(vec3(.086)+albedo*.092,albedo*.72+.084,bare);
	f0=mix(f0,vec3(.32,.44,.49),glass);
	f0+=ceramic*vec3(.08,.095,.105)+anodized*vec3(.118,.09,.28);
	c+=spec*mix(f0,vec3(.81),fresnel)*(1.-matte*.66);
	c+=edge*edge*edge*vec3(.57,.81,1.)+fresnel*vec3(.15,.23,.34);
	c+=vec3(.98,.31,.069)*amber*amber*amber*amber*.89;
	c*=.54+.46*smoothstep(-.05,.48,wp.y);
	c*=(.89+.14*smoothstep(-.21,.2,lp.y))*(.972+grain*.049);
	c=mix(c,COLOR.rgb*1.42,step(.92,COLOR.a));
	if(dent.w>0.){
		if(prior_dent.w>0.) c=scuff(c,lp,prior_dent,prior_axis,spec,key,0.);
		c=scuff(c,lp,dent,axis_grade,spec,key,residual_heat);
	}
	vec3 delta=flash.xyz-wp;
	c+=flash_color*(flash.w/(.21+dot(delta,delta)))*(.23+.77*max(dot(delta,n),0.));
	// Soft rolloff preserves contour highlights in the mobile LDR framebuffer.
	vec3 shoulder=max(c-.79,vec3(0));
	c=min(c,vec3(.79))+shoulder/(1.+shoulder*4.74);
	ALBEDO=c;
}

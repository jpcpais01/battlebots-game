shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D figures : filter_linear_mipmap,repeat_disable;
uniform float cheer;
uniform float clock;
uniform vec3 team:source_color;
varying vec3 tint;
varying float flash;

void vertex(){
	float phase=UV2.x;
	float arm=UV2.y;
	float noise=sin(phase*13.);
	float surge=sin(clock*(7.+noise*1.7)+phase);
	float sector=VERTEX.x*.52+VERTEX.z*.4;
	float sweep=max(0.,cos(sector+clock*.76));
	float follow=sweep*sweep;
	follow*=follow;
	follow*=follow;
	float lag=.12+.08*noise+.035*sector;
	float reaction=smoothstep(.03,.63,cheer)*(1.-smoothstep(.80,1.,cheer+lag));
	// Reach above the normal cheer on a last-second recovery.
	reaction=max(reaction,1.42*smoothstep(.82,1.32,cheer));
	float response=reaction*(.7+.3*noise)+.095*follow;
	float rise=response*(.13+.095*surge);
	VERTEX.y+=sin(clock*3.+phase)*.021+rise;
	VERTEX.y+=arm*(response*(.28+.13*surge)+.038*sin(phase+clock*4.45));
	VERTEX.x+=(.025+arm*(.043+.109*response))*cos(phase+clock*4.1);
	float key=.145+.031*surge+response*.11+follow*.16;
	tint=vec3(.76,.87,1.)*key+team*follow*.122;
	tint*=1.-.56*smoothstep(1.4,4.7,VERTEX.y);
	flash=COLOR.a*smoothstep(.94,1.,sin(clock*2.7+phase*37.))*(.54+.46*response);
}
void fragment(){
	vec4 fan=texture(figures,UV);
	ALPHA=fan.a;
	ALPHA_SCISSOR_THRESHOLD=.43;
	vec2 phone=fract(UV*8.)-vec2(.476,.648);
	float point=max(0.,1.-dot(phone,phone)*940.);
	ALBEDO=vec3(.01,.021,.042)+fan.rgb*tint+vec3(.59,.83,1.)*point*flash;
}

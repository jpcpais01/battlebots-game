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
	float row=VERTEX.y;
	float head=1.-smoothstep(.29,.83,fract(UV.y*8.));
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
	// Lean along the tangent of each seating bank, with the waist anchored.
	vec3 sidestep=vec3(-NORMAL.z,0.,NORMAL.x);
	VERTEX+=sidestep*(.039*head+arm*(.043+.109*response))*cos(phase+clock*4.1);
	// The diagonal banks have tungsten lamps, the straight ones daylight.
	// Fall into shadow under the balcony; leave shoulders and hands lit.
	vec2 side=abs(NORMAL.xz);
	float warm=smoothstep(.26,.55,min(side.x,side.y));
	vec3 lamp=mix(vec3(.58,.8,1.),vec3(1.,.72,.52),warm);
	float key=(.122+.036*noise+.087*response+.149*follow)*(.42+.68*head);
	tint=(vec3(.018,.031,.061)+lamp*key+team*follow*.067);
	tint*=1.-.5*smoothstep(1.34,4.7,row);
	flash=COLOR.a*smoothstep(.9,1.,sin(clock*2.7+phase*37.))*(.58+.42*response);
}
void fragment(){
	vec4 fan=texture(figures,UV);
	ALPHA=fan.a;
	ALPHA_SCISSOR_THRESHOLD=.43;
	vec2 phone=fract(UV*8.)-vec2(.476,.648);
	float d=dot(phone,phone);
	float point=max(0.,1.-d*695.)+.183/(1.+143.*d);
	ALBEDO=vec3(.009,.017,.031)+fan.rgb*tint+vec3(.59,.83,1.)*point*flash;
}

shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D figures : filter_linear_mipmap,repeat_disable;
uniform float cheer;
uniform bool tunnels;
uniform float clock;
uniform vec3 team:source_color;
varying vec3 tint;
varying float flash;

void vertex(){
	float phase=UV2.x;
	if(phase>10.){
		if(tunnels) VERTEX.y-=8.;
		phase-=12.56637061;
	}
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
	// A roar travels out from the lower bowl. Fans catch alternating
	// corner lights along the leading edge, including recorded reactions.
	float wave=max(0.,cos(sector*1.37-clock*3.4+row*.48));
	wave=wave*wave*wave*smoothstep(.15,.96,cheer);
	response+=wave*.49;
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
	float key=(.163+.048*noise+.132*response+.245*follow)*(.4+.71*head);
	tint=(vec3(.018,.031,.061)+lamp*key+team*follow*.067);
	float far_seat=smoothstep(2.,8.,row);
	tint*=1.-.52*far_seat;
	tint+=vec3(.018,.04,.083)*far_seat;
	// Travelling light catches raised hands and shoulders across a section.
	tint+=lamp*head*follow*(.086+.19*reaction);
	tint+=wave*mix(vec3(.045,.31,.53),vec3(.59,.15,.04),warm)*(.33+.56*head);
	// Phones rise section by section on the sound of the count.
	// Use the replay clock, keeping each seat stable through a rewind.
	float screen=smoothstep(.41,.98,sin(clock*1.17+phase*37.));
	float capture=smoothstep(.74,1.,sin(clock*3.1+phase*17.-row*.43));
	flash=COLOR.a*(screen*.76+capture*(.47+wave+response))* (1.+far_seat*.67);
	tint+=flash*vec3(.038,.107,.185)*head;
}
void fragment(){
	vec4 fan=texture(figures,UV);
	ALPHA=fan.a;
	ALPHA_SCISSOR_THRESHOLD=.43;
	vec2 phone=fract(UV*8.)-vec2(.476,.648);
	float d=dot(phone,phone);
	float point=max(0.,1.-d*212.)+.28/(1.+104.*d);
	ALBEDO=vec3(.009,.017,.031)+fan.rgb*tint+vec3(.59,.83,1.)*point*flash;
}

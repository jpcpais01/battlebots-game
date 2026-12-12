shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float cheer;
uniform float clock;
uniform vec3 team:source_color;
varying vec3 tint;

void vertex(){
	float phase=UV.x;
	float arm=UV.y;
	float noise=sin(phase*13.);
	float surge=sin(clock*(7.+noise*1.7)+phase);
	float sector=VERTEX.x*.52+VERTEX.z*.4;
	float sweep=max(0.,cos(sector+clock*.76));
	float follow=sweep*sweep;
	follow*=follow;
	follow*=follow;
	// Delay the reaction across the terraces. Each spectator's torso,
	// elbows, hands and phone share a phase and follow the replay clock.
	float lag=.12+.08*noise+.035*sector;
	float reaction=smoothstep(.03,.63,cheer)*(1.-smoothstep(.80,1.,cheer+lag));
	float response=reaction*(.7+.3*noise)+.095*follow;
	float rise=response*(.13+.095*surge);
	VERTEX.y+=sin(clock*3.+phase)*.021+rise;
	VERTEX.y+=arm*(response*(.28+.13*surge)+.038*sin(phase+clock*4.45));
	VERTEX.x+=arm*(.043+.109*response)*cos(phase+clock*6.4);
	float key=.18+.035*surge+response*.17+follow*.23;
	float rim=clamp(dot(NORMAL,vec3(.73,.55,-.4)),0.,1.);
	float facing=.70+.30*abs(NORMAL.y);
	tint=COLOR.rgb*(vec3(.76,.83,1.)*key*facing+team*follow*.27)+vec3(.009,.015,.029);
	tint+=vec3(.047,.099,.156)*rim*rim*rim*(.45+follow);
	tint*=1.-.43*smoothstep(1.4,4.7,VERTEX.y);
	if(COLOR.b>.91){
		float phone=smoothstep(.79,.995,sin(clock*3.47+phase*37.));
		tint=COLOR.rgb*(.18+.58*phone+.23*response);
	}
}
void fragment(){ ALBEDO=tint; }

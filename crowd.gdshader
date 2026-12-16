shader_type spatial;
render_mode unshaded,cull_disabled;
// Upper bowl only. The front five rows are skinned in ringside.gdshader.
uniform sampler2D figures : filter_linear_mipmap,repeat_disable;
uniform float cheer;
uniform float clock;
uniform vec3 team:source_color;
varying vec3 tint;
void vertex(){
	float phase=UV2.x;
	float weight=UV2.y;
	float noise=sin(phase*13.);
	float sector=VERTEX.x*.52+VERTEX.z*.4;
	float row=VERTEX.y;
	float follow=pow(max(0.,cos(sector+clock*.76)),6.);
	float lag=.15+.11*noise+.022*row;
	float reaction=smoothstep(lag,.69+lag,cheer)+.58*smoothstep(.73+lag,1.32+lag,cheer);
	float wave=max(0.,cos(sector*1.37-clock*3.4+row*.48));
	wave=wave*wave*wave*smoothstep(.15,.96,cheer);
	float response=reaction*(.7+.3*noise)+.095*follow+wave*.49;
	float hop=sin(clock*(7.+noise*1.7)+phase);
	VERTEX.y+=weight*(sin(clock*3.+phase)*.031+response*(.18+.108*hop));
	VERTEX+=vec3(-NORMAL.z,0.,NORMAL.x)*weight*(.079+.121*response)*cos(phase+clock*4.1);
	float warm=smoothstep(.26,.55,min(abs(NORMAL.x),abs(NORMAL.z)));
	vec3 lamp=mix(vec3(.58,.8,1.),vec3(1.,.72,.52),warm);
	float key=(.296+.085*noise+.16*response+.23*follow)*(.42+.84*weight);
	tint=(vec3(.018,.031,.061)+lamp*key+team*follow*.067);
	tint*=1.-.39*smoothstep(3.,11.,row);
	tint+=lamp*weight*follow*(.086+.19*reaction);
	tint+=wave*mix(vec3(.045,.31,.53),vec3(.59,.15,.04),warm)*(.33+.56*weight);
}
void fragment(){
	vec4 fan=texture(figures,UV);
	ALPHA=fan.a;
	ALPHA_SCISSOR_THRESHOLD=.42;
	ALBEDO=vec3(.016,.033,.062)+fan.rgb*tint;
}

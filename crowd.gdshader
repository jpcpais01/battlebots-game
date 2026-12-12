shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float cheer;
varying float light;
varying float phone;
void vertex(){
	float phase=UV.x;
	float arm=UV.y;
	float noise=sin(phase*13.);
	float surge=sin(TIME*(7.+noise*1.7)+phase);
	float wave=smoothstep(.2,1.,sin(TIME*2.+VERTEX.x*.59+VERTEX.z*.4));
	float response=clamp(cheer*(.67+.33*noise)+.18*wave,0.,1.);
	VERTEX.y+=sin(TIME*3.+phase)*.023+response*(.105+.12*surge);
	VERTEX.y+=arm*(response*(.21+.18*surge)+.038*sin(phase+TIME*4.45));
	VERTEX.x+=arm*(.043+.109*response)*cos(phase+TIME*6.4);
	float follow=pow(max(0.,cos(VERTEX.x*.52+VERTEX.z*.4+TIME*.76)),10.);
	light=(.235+.072*surge+.236*cheer+follow*.44)*(.61+.39*max(0.,NORMAL.y));
	phone=COLOR.b>.91 ? (smoothstep(.82,.985,sin(TIME*3.47+phase*37.))+.16) : 0.;

}
void fragment(){
	ALBEDO=COLOR.rgb*(COLOR.b>.91?vec3(phone):light*vec3(.71,.84,1.))+vec3(.008,.015,.035);
}

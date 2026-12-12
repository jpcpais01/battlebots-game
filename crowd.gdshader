shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float cheer;
varying float light;
void vertex(){
	if(dot(VERTEX.xz,INV_VIEW_MATRIX[2].xz)>2.0){ VERTEX.y-=24.; }
	float phase=VERTEX.x*3.+VERTEX.z*4.;
	float surge=sin(TIME*9.+phase);
	VERTEX.y+=sin(TIME*3.+phase)*.034+cheer*(.21+.22*surge);
	light=(.33+.087*surge+.24*cheer)*(.54+.46*max(0.,NORMAL.y));
}
void fragment(){
	ALBEDO=COLOR.rgb*(COLOR.b>.9?max(.08,sin(TIME*7.+VERTEX.x*63.)):light);
}

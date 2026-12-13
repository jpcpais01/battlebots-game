shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D facade : filter_linear_mipmap,repeat_enable;
varying vec3 world;
varying vec3 normal_world;
const vec3 SUN_DIR = vec3(-.76,.592,.266);
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world = MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment(){
	vec3 eye=CAMERA_POSITION_WORLD-world;
	float distance_to_view=length(eye);
	vec3 v=normalize(eye);
	vec3 n=normalize(normal_world);
	if(dot(n,v)<0.)n=-n;
	vec3 r=reflect(-v,n);
	float direct=max(dot(n,SUN_DIR),0.);
	float depth=smoothstep(-3.3,1.42,world.y);
	float glow=pow(max(0.,dot(r,SUN_DIR)),18.);
	vec3 warm=vec3(1.,.844,.605);
	vec3 c=COLOR.rgb*(vec3(.39,.509,.654)+warm*(direct*.94+.21*n.y));
	if(COLOR.a>.65 && COLOR.a<.8){
		// Course UVs follow the curved panels, including the sky lobbies.
		vec3 panel=texture(facade,UV).rgb;
		float horizon=smoothstep(-.05,.29,r.y+.03*(panel.g-.5));
		float gleam=pow(max(0.,dot(r,normalize(vec3(-.34,.16,.94)))),64.);
		float facet=.5+.5*dot(n,vec3(-.9,.15,.41));
		vec3 glass=COLOR.rgb*(.25+.39*depth+.52*direct);
		vec3 sky=mix(vec3(.016,.09,.16),vec3(.31,.77,.94),horizon);
		float gold=smoothstep(.57,.90,facet);
		sky=mix(sky,vec3(1.,.614,.252),gold*(.18+.82*horizon));
		// Adjacent towers break up the reflection on the lower floors.
		float building=floor(r.x*19.+world.x*.64);
		float reflected=fract(52.982*fract(building*.06711));
		float shade=smoothstep(.17*reflected-.12,.17*reflected-.092,r.y);
		float facing=1.-abs(dot(n,v));
		float veil=.5+.5*sin(r.x*18.+world.y*.82);
		glass=mix(glass,sky,.15+.17*depth+.32*facing+.07*veil);
		glass*=.54+.46*shade;
		glass*=.75+.42*panel.g;
		glass+=warm*(panel.b*.91+.81*gleam);
		float floor_line=max(panel.r,0.);
		c=mix(glass,vec3(.022,.061,.10),floor_line*.85);
		c+=vec3(.656,.856,.995)*smoothstep(.75,1.,floor_line)*(.17+.37*direct);
		c+=warm*(.36*pow(max(0.,dot(r,normalize(vec3(-.46,.13,.87)))),12.))*depth;
	}else if(abs(COLOR.a-.34)<.008){
		vec3 fleck=texture(facade,world.xy*1.24+world.z*.97).rgb;
		c=COLOR.rgb*(vec3(.39,.47,.54)+.63*max(n.y,0.)+warm*(.34*direct+fleck.g*.35));
	}else if(COLOR.g>COLOR.r*1.12 && COLOR.g>COLOR.b){
		c*=.77+.36*max(n.y,0.);
		c+=vec3(.21,.22,.02)*direct;
	}else{
		c+=warm*(.22*glow+.086*max(n.y,0.));
	}
	c*=.725+.275*depth;
	// Soft shadows where quay towers meet their waterfront plinth.
	if(world.y < -2.91 && world.z > -25.){
		float d = length((vec2(abs(world.x),world.z)-vec2(4.72,-19.58))*vec2(.65,1.));
		c*=.47+.53*smoothstep(.72,2.28,d);
	}
	c+=warm*glow*.23;
	// Haze builds with distance, never with screen position.
	float haze=.031+.79*smoothstep(21.,84.,distance_to_view);
	vec3 air=mix(vec3(.657,.801,.914),vec3(1.,.767,.519),pow(max(0.,dot(-v,normalize(vec3(-.1,.132,-1.)))),40.));
	ALBEDO=mix(c,air,haze);
}

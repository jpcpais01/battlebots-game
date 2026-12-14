shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D facade : filter_linear_mipmap,repeat_enable;
uniform sampler2D canopy : filter_linear_mipmap,repeat_disable;
uniform sampler2D clouds : filter_linear,repeat_enable;
uniform sampler2D shadow_map : filter_linear,repeat_disable;
varying vec3 world;
varying vec3 normal_world;
varying vec3 sunspace;
const vec3 SUN_DIR = normalize(vec3(-.72,.59,-.34));
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world = MODEL_NORMAL_MATRIX*NORMAL;
	// Match the sun camera in tests/bake_bay.gd.
	vec3 across=normalize(cross(vec3(0.,1.,0.),SUN_DIR));
	vec3 up=cross(SUN_DIR,across);
	vec3 offset=world-vec3(0.,0.,-21.);
	sunspace=vec3(.5+dot(offset,across)/35.,.5-dot(offset,up)/35.,40.-dot(offset,SUN_DIR));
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
	vec2 range=abs(sunspace.xy-.5);
	float shadow=0.;
	if(max(range.x,range.y)<.5){
		float nearest=dot(texture(shadow_map,sunspace.xy).rg,vec2(80.,80./255.));
		float delta=sunspace.z-nearest;
		shadow=smoothstep(.04,.12,delta)*smoothstep(.0,.015,.5-max(range.x,range.y));
	}
	float light=direct*(1.-shadow);
	vec3 c=COLOR.rgb*(vec3(.44,.576,.731)+warm*(light*.89+.18*n.y));
	if(COLOR.a>.65 && COLOR.a<.8){
		vec3 panel=texture(facade,UV).rgb;
		// Adjacent panes have slightly different pitch, so a moving
		// highlight breaks up across the curtain wall.
		float pitch=r.y+.043*(panel.g-.5);
		float az=atan(r.x,r.z);
		vec3 cloud=texture(clouds,vec2(.55+az/6.283,clamp(.992-pitch*1.98,.01,.99))).rgb;
		float horizon=smoothstep(-.072,.19,pitch);
		vec3 sky=mix(vec3(.041,.122,.18),vec3(.156,.66,.97),horizon);
		sky=mix(sky,vec3(.916,.975,1.),horizon*cloud.r*.79);
		float gold=pow(max(0.,dot(r,normalize(vec3(-.57,.14,.82)))),9.);
		float gleam=pow(max(0.,dot(r,normalize(vec3(-.54,.162,.84)))),147.);
		sky=mix(sky,vec3(1.,.678,.302),gold*(.32+.68*horizon));
		float facing=1.-abs(dot(n,v));
		vec3 glass=COLOR.rgb*(.37+.417*depth+.18*light);
		glass=mix(glass,sky,.18+.36*depth+.29*facing);
		// Darken the recessed floors behind reflective panes. A second,
		// displaced edge reads as glazing at grazing angles.
		float backlight=smoothstep(.22,.74,panel.b);
		float bay=1.-smoothstep(.37,.84,panel.r);
		glass*=.69+.51*panel.g;
		glass+=vec3(.19,.097,.04)*bay*backlight*(1.-facing);
		glass+=vec3(.076,.124,.15)*bay*facing*facing;
		glass*=1.-.16*shadow*bay;
		glass+=warm*(panel.b*1.1+gleam*(.26+.37*panel.g));
		c=mix(glass,vec3(.018,.064,.125),panel.r*.83);
		c+=vec3(.73,.88,.99)*smoothstep(.73,1.,panel.r)*(.24+.27*light);
		c+=warm*(.26*gold+.12*light)*depth;
	}else if(abs(COLOR.a-.34)<.01){
		vec4 leaf=texture(canopy,UV);
		if(leaf.a<.37)discard;
		c=leaf.rgb*COLOR.rgb*vec3(1.15,1.08,1.22);
	}else{
		c+=warm*(.46*glow+.086*max(n.y,0.));
	}
	c*=(.79+.21*depth)*(1.-shadow*.29);
	// Low sunlight bleeds around the water-facing edges of the towers.
	float scatter=pow(max(0.,dot(-v,normalize(vec3(-.108,.097,-1.)))),95.);
	c+=vec3(.39,.187,.062)*scatter*depth;
	float haze=.029+.79*smoothstep(22.,64.,distance_to_view);
	vec3 air=mix(vec3(.659,.843,.988),vec3(1.,.804,.61),pow(max(0.,dot(-v,normalize(vec3(-.1,.132,-1.)))),40.));
	ALBEDO=mix(c,air,haze);
}

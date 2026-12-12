shader_type spatial;
render_mode unshaded,cull_disabled;

uniform sampler2D finish_map : filter_linear_mipmap,repeat_enable;

// Bake the falloff of the garage fixtures into one opaque surface.
void fragment(){
	vec2 p=(UV-.5)*vec2(12.,7.);
	vec2 q=vec2(abs(p.x),p.y);
	float d=dot(p,p);
	vec2 edge=q-vec2(1.76,-.55);
	float spot=dot(edge,edge);
	vec3 ambient=vec3(.023,.042,.068)+vec3(.135,.242,.356)/(1.+d*.36);
	vec3 pool=vec3(.083,.218,.323)/(1.+dot(q-vec2(1.81,.38),q-vec2(1.81,.38))*1.18);
	ambient+=pool+vec3(.138,.33,.557)/(1.+spot*11.);
	ambient*=.84+.16*smoothstep(-.4,.45,p.y);
	// Ribbed doors in the lamp recess. Break up the bright pool,
	// leaving the center calm to keep the silhouette readable.
	float r=length(p+vec2(0.,-.20));
	vec4 grain=texture(finish_map,p*.53)-.5;
	vec2 joint=abs(fract((p+vec2(.0,.13))*vec2(1.34,.826))-.5);
	float seam=min(joint.x,joint.y);
	float panel=smoothstep(.87,1.96,r);
	float reveal=smoothstep(.006,.018,seam);
	ambient*=.82+.24*grain.r+.15*grain.g-.4*panel*(1.-reveal);
	ambient+=panel*vec3(.043,.061,.084)*(1.-smoothstep(.004,.012,abs(seam-.021)));
	float slat=abs(fract(p.y*11.)-.5);
	ambient*=1.-.24*(1.-smoothstep(.977,1.88,r))*(1.-smoothstep(.03,.16,slat));
	ambient+=vec3(.038,.069,.096)/(1.+240.*(r-1.72)*(r-1.72));
	ambient+=vec3(.32,.079,.019)*smoothstep(1.32,2.1,q.x)/(1.+8.*(q.y-1.13)*(q.y-1.13));
	// Backlight the darker door pocket behind the viewing turntable.
	float inner=1.-smoothstep(.72,1.93,r);
	ambient=mix(ambient,ambient*vec3(.46,.51,.63),inner);
	ambient+=vec3(.164,.35,.51)/(1.+22.*(r-1.42)*(r-1.42));
	ambient+=vec3(.062,.098,.127)*smoothstep(.1,.98,inner)*smoothstep(.1,1.2,q.y);
	ALBEDO=ambient;
}

shader_type spatial;
render_mode unshaded,cull_disabled;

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
	ALBEDO=ambient;
}

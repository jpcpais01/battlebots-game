shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform float sway;
uniform float surge;
uniform float clock;
void vertex(){
	if(UV.x>14.5){
		VERTEX+=NORMAL*UV.y*(1.9*sin(clock*.81+dot(NORMAL.xz,vec2(1.7,-2.1))));
	}else if(UV.x<1.5){
		// Move both lower corners equally, along the local rail.
		VERTEX+=NORMAL*sway*UV.y;
	}
}
void fragment(){
	ALBEDO=COLOR.rgb;
	if(UV.x>14.5){
		float beam=1.-smoothstep(.0,.5,abs(UV.x-15.5));
		ALPHA=(.16+.19*surge)*beam*beam*pow(1.-UV.y,1.43);
	}else if(UV.x>12.5){
		// Side wings of the LED fascia chase from the middle towards the aisles.
		vec2 q=abs(UV-vec2(13.5,.5))*2.;
		float stripe=fract(q.x*10.-q.y*.37-clock*.64);
		float chase=1.-smoothstep(.015,.22,abs(q.x-.26-.63*fract(clock*.36)));
		float guard=smoothstep(.36,.6,q.x)*(1.-smoothstep(.82,.93,q.x));
		float pulse=1.-smoothstep(.0,.13,abs(q.x-.88+.62*fract(clock*.96)));
		float lit=guard*(.11+.53*chase+.17*surge+.52*pulse*surge)*smoothstep(.42,.55,stripe);
		float rim=smoothstep(.72,.96,q.y);
		ALPHA=.045+.26*rim+lit*(1.-rim);
	}else if(UV.x>8.5){
		vec2 q=abs((UV-vec2(UV.x>10.5 ? 11.5 : 9.5,.5))*2.);
		if(UV.x>10.5)q=q.yx;
		ALPHA=.194*(1.-smoothstep(.75,1.,q.x))*(1.-q.y)/(1.+8.*q.y*q.y);
	}else if(UV.x>6.5){
		vec2 q=abs((UV-vec2(7.5,.5))*2.);
		float d=dot(q,q);
		float ring=1.-smoothstep(.0,1.,d);
		float streak=(1.-q.x)/(1.+420.*q.y*q.y);
		ALPHA=ring*(1.+.38*surge)*(.48/(1.+8.*d)+.35*streak);
	}else if(UV.x>1.5){
		// Filter each bank of wire independently and vary the highlight
		// near the supports, where the corner lamps graze the weave.
		vec2 grid=vec2(UV.x+UV.y,UV.x-UV.y)*10.;
		vec2 d=abs(fract(grid+.5)-.5);
		vec2 footprint=max(fwidth(grid),vec2(.02));
		vec2 wire=(1.-smoothstep(vec2(.0),footprint,d))*min(vec2(1.),.083/footprint);
		float rail=1.-smoothstep(0.,.34,abs(UV.y-1.94));
		float edge=smoothstep(1.48,2.,abs(UV.x-4.));
		float highlight=max(wire.x,wire.y*.69);
		ALPHA=(.128+.31*rail+.103*edge)*highlight;
	}else{
		float side=1.-smoothstep(.0,.5,abs(UV.x-.5));
		ALPHA=.224*side*(1.-UV.y)*(1.-UV.y*.68);
	}
}

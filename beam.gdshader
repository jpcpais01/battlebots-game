shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
void vertex(){
	if(UV.x<1.5){
		VERTEX.x+=.39*sin(TIME*.56+VERTEX.x*.58+VERTEX.z*.4)*UV.y;
	}
}
void fragment(){
	ALBEDO=COLOR.rgb;
	if(UV.x>8.5){
		vec2 q=abs(fract(UV)*2.-1.);
		if(UV.x>10.5)q=q.yx;
		ALPHA=.22*(1.-smoothstep(.75,1.,q.x))*(1.-q.y)/(1.+8.*q.y*q.y);
	}else if(UV.x>6.5){
		vec2 q=abs((UV-vec2(7.5,.5))*2.);
		float d=dot(q,q);
		float ring=1.-smoothstep(.0,1.,d);
		float streak=(1.-q.x)/(1.+380.*q.y*q.y);
		ALPHA=ring*(.49/(1.+8.*d)+.49*streak);
	}else if(UV.x>1.5){
		// Filter the two directions of wire as the camera moves. Drop
		// contrast before the diamonds become smaller than a few pixels.
		vec2 grid=vec2(UV.x+UV.y,UV.x-UV.y)*10.;
		vec2 d=abs(fract(grid+.5)-.5);
		vec2 footprint=max(fwidth(grid),vec2(.02));
		vec2 wire=(1.-smoothstep(vec2(.0),footprint,d))*min(vec2(1.),.083/footprint);
		float weave=max(wire.x,wire.y);
		float rail=1.-smoothstep(0.,.34,abs(UV.y-1.94));
		ALPHA=(.205+.31*rail)*weave;
	}else{
		float side=1.-smoothstep(.0,.5,abs(UV.x-.5));
		ALPHA=.30*side*(1.-UV.y)*(1.-UV.y*.68);
	}
}

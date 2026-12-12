shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D finish_map : filter_linear_mipmap, repeat_enable;
varying vec2 floor_uv;
varying vec4 shape;
varying float along;
void vertex(){
	shape=INSTANCE_CUSTOM;
	floor_uv=(MODEL_MATRIX*vec4(VERTEX,1.)).xz*.58;
	// QuadMesh runs from a at UV.y=1 to b at UV.y=0. Exclude the caps.
	along=.5+(.5-UV.y)*(shape.x+1.)/max(.01,shape.x);
}
void fragment(){
	vec2 p=abs(UV*2.-1.);
	float t=clamp(along,0.,1.);
	float cap=p.y*(shape.x+1.)-shape.x;
	p.y=max(0.,cap);
	float opacity=COLOR.a*(1.-max(-shape.w,0.)-shape.w*t);
	if(shape.z<0.){
		// The loaded end is darkest, with clearance between Vector's
		// two toe pads. Square off the industrial tread and shield boot.
		if(shape.z< -3.5){
			float fork=smoothstep(.13,.91,t);
			p.x=abs(p.x-.55*fork)*2.33;
		}else if(abs(shape.z+2.)<.5){
			p.x*=1.+.33*t;
		}else{
			p.x=max(0.,p.x-.47)*1.91;
		}
		p.y*=2.7;
	}else if(shape.z>1.5){
		// Neighboring links share the joint. Feather their ends instead
		// of double-darkening a circle around every elbow and knee.
		opacity*=1.17-.65*smoothstep(-.91,.34,cap);
		p*=1.+.5*(max(shape.w,0.)-shape.w*t);
	}else if(shape.z>0.){
		// The reflected image diffuses away from the deck contact.
		// Break up the reflection with the same abrasion as the deck.
		// Eco submits no reflected bands.
		vec4 grain=textureLod(finish_map,floor_uv,1.6+2.*t)-.5;
		opacity*=(1.-.9*t)*clamp(1.+grain.g*.8+grain.a*1.2,.42,1.41);
	}
	float coverage=1.-smoothstep(shape.y,1.,dot(p,p));
	ALBEDO=COLOR.rgb;
	ALPHA=coverage*opacity;
}

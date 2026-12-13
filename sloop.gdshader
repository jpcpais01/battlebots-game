shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float sea_time;
varying vec3 world;
varying vec3 outward;

void vertex(){
	if(UV.x>3.5){
		float free=UV.x-4.;
		VERTEX.z+=.038*free*sin(sea_time*6.8-8.*free);
		VERTEX.y+=.019*free*sin(sea_time*4.2-5.*free);
	}else if(UV.x>=0.){
		float chord=UV.x>1.5 ? UV.x-2. : UV.x;
		// Hold the luff and corners fixed as the leech breathes.
		VERTEX.z+=.026*chord*sin(PI*UV.y)*sin(2.7*sea_time+UV.y*5.-chord*2.);
	}
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	outward=MODEL_NORMAL_MATRIX*NORMAL;
}

float band(float x,float width){
	float aa=max(.0001,fwidth(x)*.56);
	return 1.-smoothstep(width-aa,width+aa,abs(x));
}

void fragment(){
	// The sea is drawn on the sky mesh, so clip at its virtual plane.
	float waterline=world.y;
	if(waterline<.019){
		waterline+=.009*sin(world.x*22.+sea_time*3.)+.005*sin(world.x*12.-sea_time*2.);
		if(waterline<0.) discard;
	}
	vec3 eye=normalize(CAMERA_POSITION_WORLD-world);
	vec3 rgb=COLOR.rgb;
	if(UV.x>3.5){
		rgb=mix(vec3(1.,.276,.053),vec3(1.,.61,.12),.5+.5*sin(sea_time*6.8-8.*UV.x));
	}else if(UV.x>=0.){
		bool jib=UV.x>1.5;
		float u=UV.x-(jib ? 2. : 0.);
		float v=UV.y;
		// Cross-cut sailcloth panels and a swept two-tone racing stripe.
		float cut=v-(1.-v)*u*(jib ? .105 : .063);
		float stripe=v+u*.14*(1.-v);
		rgb=vec3(1.,.979,.924);
		if(!jib){
			rgb=mix(rgb,vec3(.043,.16,.29),band(stripe-.159,.029));
			rgb=mix(rgb,mix(vec3(1.,.565,.138),vec3(.982,.245,.068),u),band(stripe-.307,.104));
			rgb=mix(rgb,vec3(.975,.28,.066),band(stripe-.79,.045));
		}else{
			rgb=mix(rgb,vec3(.107,.29,.41),band(v-.047,.027));
		}
		float seam=cut*9.;
		float ruled=band(seam-floor(seam+.5),.024)*(1.-smoothstep(.2,.8,fwidth(seam)));
		float edge=min(min(u,1.-u)*(1.-v),min(v,1.-v));
		float tape=band(edge,.009)*(1.-smoothstep(.01,.06,fwidth(edge)));
		float light=.882+.14*cos((u-.25)*PI)+.061*v;
		rgb*=light*(1.-.134*ruled-.24*tape);
		rgb+=vec3(.028,.057,.091)*u;
	}else{
		vec3 n=normalize(outward);
		if(dot(n,eye)<0.)n=-n;
		float light=max(0.,dot(n,normalize(vec3(-.72,.94,.46))));
		rgb*=vec3(.59,.68,.77)+.56*light+.16*n.y;
		if(COLOR.b>COLOR.r*1.52){
			float sheen=smoothstep(-.4,.74,reflect(-eye,n).y);
			rgb+=vec3(.095,.23,.29)*sheen;
		}
		rgb+=vec3(.025,.109,.09)*(1.-smoothstep(.0,.09,world.y));
		rgb+=vec3(.17,.46,.48)*(1.-smoothstep(.0,.009,waterline));
	}
	ALBEDO=mix(rgb,vec3(.612,.835,.95),.89*smoothstep(6.,51.,length(world-CAMERA_POSITION_WORLD)));
}

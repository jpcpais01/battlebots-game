shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D calm : filter_linear_mipmap,repeat_disable;
uniform sampler2D faces : filter_linear_mipmap,repeat_disable;
uniform sampler2D apparel : filter_linear_mipmap,repeat_disable;
uniform int place;
uniform float cheer;
uniform vec2 focus;
uniform bool tunnels;
uniform float clock;
uniform vec3 team:source_color;
uniform bool studio;
varying vec3 diffuse;
varying vec3 edge;
varying flat int surface_id;
varying vec2 tile_uv;
varying float frontal;
varying flat float expression;
varying flat vec3 undertone;

mat3 frame(vec3 axis){
	vec3 y=normalize(axis);
	vec3 z=normalize(cross(vec3(1.,0.,.001),y));
	return mat3(cross(y,z),y,z);
}
mat2 turn(float t){
	float a=cos(t),b=sin(t);
	return mat2(vec2(a,b),vec2(-b,a));
}

void vertex(){
	vec4 seat=INSTANCE_CUSTOM;
	float id=floor(seat.x*36.);
	vec2 face=vec2(mod(id,6.),floor(id/6.));
	float garment=min(15.,floor(16.*seat.w));
	vec2 outfit=vec2(mod(garment,4.),floor(.25*garment));
	bool cropped=garment==1. || garment==3. || garment==7. || garment==10. || garment==14.;
	float rnd=seat.y;
	float tempo=seat.z;
	float phase=tempo*TAU;
	float style=floor(rnd*10.);
	float t=clock;
	vec3 pos=MODEL_MATRIX[3].xyz;
	float bank=pos.x*.63+pos.z*.46;
	float lag=fract(tempo*23.)*.31+.023*pos.y;
	float roar=smoothstep(.04+lag,.78+lag,cheer);
	float swell=.5+.5*sin(bank-3.5*t+pos.y*.94);
	float pulse=.5+.5*sin(phase+t*(4.4+3.1*tempo));
	float anticipation=smoothstep(.46,.96,sin(phase*3.+t*(.61+rnd)));
	float energy=fract(rnd*27.);
	float excitement=max(roar*(.46+.54*swell),anticipation*(.23+.46*energy));
	// Each row includes quiet spectators, fans on their feet and late risers.
	float stand=.41+.93*fract(17.*tempo)+lag;
	float rise=smoothstep(stand,stand+.51,cheer+.14*swell+anticipation*.16);
	float bounce=rise*(.276+.042*pulse)+.025*excitement*pulse;
	float nod=.043*sin(t*(1.72+tempo*2.)+phase)+.083*excitement*pulse;
	float lean=.028+energy*.32+nod-.212*rise+.072*anticipation;
	float shift=.067*sin(t*(.67+tempo)+phase)+excitement*.054*sin(phase+t*4.);
	int joint=int(UV2.x+.5);
	float side=UV2.y;
	vec3 p=VERTEX;
	vec3 n=NORMAL;
	float width=.776+.21*fract(tempo*13.);
	vec3 skin=COLOR.rgb*vec3(.92,.86,.811);
	expression=smoothstep(.34,.59,excitement+.23*rise+.16*energy+.09*pulse);
	vec3 dye=mix(vec3(.79,.87,1.08),vec3(1.13,.97,.85),energy)*(.8+.34*tempo);
	vec3 cloth=skin;
	undertone=skin;
	float flash=0.;
	surface_id=0;
	tile_uv=vec2(0.);
	frontal=1.;
	vec3 hip=vec3(0.,bounce,-.24*rise);
	if(joint<2){
		if(joint==0){
			surface_id=1;
			vec2 uv=vec2(.5+2.35*p.x,1.04-UV.y*1.07);
			tile_uv=(outfit+clamp(uv,vec2(.035),vec2(.965)))*.25;
			// Cast shadow from the jaw over the collar and shade underarms.
			cloth=dye*(1.-.46*smoothstep(.38,.535,p.y)*(1.-smoothstep(.0,.13,abs(p.x))));
			cloth*=1.-.37*smoothstep(.113,.18,abs(p.x));
			p.z*=.84+.27*fract(tempo*13.);
		}else cloth*=.58;
		p.x*=width;
	}else if(joint<6){
		bool long_hair=COLOR.a>.5;
		vec3 hair=vec3(.11,.087,.081);
		if(id==7. || id==14. || id==25. || id==33.) hair=vec3(.41,.389,.37);
		if(id==3.) hair=vec3(.69,.505,.343);
		if(id==10. || id==21.) hair=vec3(.32,.204,.137);
		if(joint==2){
			surface_id=2;
			// Project the portrait onto the facial planes only. Never mirror
			// the eyes onto the back of a turning head.
			vec2 uv=vec2(.5+4.07*p.x+(UV.x-.5)*.24,.431-4.32*p.y);
			tile_uv=(face+clamp(uv,vec2(.046),vec2(.954)))/6.;
			frontal=1.-smoothstep(.204,.289,abs(UV.x-.5));
			float jaw=(1.-smoothstep(-.095,-.026,p.y));
			p.y+=jaw*(.009-.014*expression*(.73+.42*pulse));
			// Crop follows the scalp, including grey hair and receding hairlines.
			float crown=smoothstep(.064,.112,p.y);
			float volume=(id==20. || id==18. || id==2.)?0.:fract(id*.428);
			p.y+=crown*(.013*volume-.004);
			p.xz*=1.+crown*.159*volume;
			frontal*=1.-.96*crown;
			if(id==20. || id==2.) hair=skin*.61;
			cloth=vec3(1.);
			undertone=hair;
		}else if(joint==3){
			if(side!=0.){
				// Locks drape over the shoulder, outside the cheek.
				p.x+=side*(.08+.012*UV.y);
				p.y+=.028*(energy-.5);
				p.z-=.006+.042*(1.-UV.y);
			}
			if(!long_hair) p=vec3(0.);
			p.y*=1.-.28*rnd;
			if(side==0.) p.z+=.021;
			p.y-=.008;
			if(p.y<-.073) p.x*=.95+.1*rnd;
			cloth=hair*(.63+.32*n.y+.45*abs(n.z));
		}else{
			p+=vec3(.076*side,-.014,.006);
			cloth*=long_hair?.44:.79;
		}
		p.x*=.93+.126*tempo;
		p.y*=.94+.081*rnd;
		vec2 look=normalize(focus-pos.xz+vec2(.0001));
		float bearing=dot(look,normalize(MODEL_MATRIX[0].xz));
		float aside=smoothstep(.86,1.,sin(t*.72+phase+bank));
		mat2 glance=turn(clamp(bearing,-.75,.75)+.085*sin(t*1.37+phase)+.51*aside*(2.*rnd-1.));
		mat2 tilt=turn(lean+nod+.011-.041*pos.y+.067*rise);
		p.yz=tilt*p.yz;
		n.yz=tilt*n.yz;
		p.xz=glance*p.xz;
		n.xz=glance*n.xz;
		p+=vec3(0.,.673,-.043);
	}else if(joint<11 || joint>=14){
		vec3 shoulder=vec3(.181*side*width,.449,-.008);
		bool phone=style==1. && side>0.;
		bool applause=style==2. || style==4. || style==9.;
		float active=clamp(excitement+.125*anticipation,0.,1.);
		float lift=.5+.5*sin(phase+t*(5.6+tempo*2.23)+side*.34);
		float leading=step(0.,side*(tempo-.5));
		float pump=style==0.?active:active*(.21+.79*leading);
		if(style==5.) pump=.25+.75*pump;
		if(style==6. || style==1.) pump*=.1;
		float raise=smoothstep(.14,.81,pump);
		vec3 hand=vec3(side*(.049+.099*energy),-.321+.073*pulse,-.326);
		float openness=.49;
		if(applause){
			float clap=.5+.5*cos(t*(11.+tempo*7.)+phase);
			float level=smoothstep(.083,.42,active+.22*tempo);
			hand=mix(hand,vec3(side*(.034+.142*clap),-.068+.241*active,-.355),level);
			openness=.96;
		}else if(phone){
			hand=vec3(.165,.033+active*.149,-.369+.019*pulse);
			openness=.18;
		}else{
			if(style==3. && leading>.5) hand=vec3(.115*side,.067,-.178);
			if(style==6.) hand=vec3(-.146*side,-.175+.043*side,-.168);
			if(style==8.) hand=vec3(.119*side,.09+.025*pulse,-.173);
			hand=mix(hand,vec3(side*(.214+.066*lift),.306+.184*lift,-.21),raise);
			openness=style==8.?.89:.6-.55*raise;
		}
		hand.y+=shoulder.y;
		vec3 arm=hand-shoulder;
		float len=length(arm);
		vec3 axis=arm/len;
		float along=(len*len+.302*.302-.264*.264)/(2.*len);
		vec3 pole=vec3(side*.37,-1.,.21-.56*raise);
		vec3 elbow=shoulder+along*axis+normalize(pole-axis*dot(pole,axis))*sqrt(max(.0,.302*.302-along*along));
		vec3 upper=normalize(elbow-shoulder);
		vec3 fore=normalize(hand-elbow);
		if(joint==6){
			float h=p.y;
			bool bend=abs(h-.302)<.001;
			mat3 bone=frame(bend?upper+fore:(h<.302?upper:fore));
			vec3 center=h<.302?shoulder+upper*h:elbow+fore*(h-.302);
			p=(bone*vec3(p.x,0.,p.z))*(cropped?.91:1.04)+center;
			n=bone*n;
			// Match sleeve panels to the shoulder in the same garment.
			surface_id=3;
			frontal=cropped?1.-smoothstep(.16,.215,h):1.;
			vec2 uv=vec2(.104+.059*sin(TAU*UV.x),.088+.838*UV.y);
			tile_uv=(outfit+uv)*.25;
			cloth=dye;
			undertone=skin/dye;
			cloth*=.73+.27*smoothstep(.0,.065,abs(h-.302));
		}else if(joint!=10){
			mat3 palm=frame(mix(fore,vec3(0.,1.,-.14),phone?.94:(applause?.71:.21)));
			// Curl about the knuckles instead of scaling a mitten.
			float curl=1.-openness;
			if(joint==7){
				p+=vec3(-.019*side,0.,-.037+.016*curl);
			}else if(p.y>.072){
				float bend=curl*smoothstep(.072,.144,p.y);
				p.x-=side*.036*bend;
				p.y-=.057*bend;
				p.z+=.013*bend;
			}
			cloth*=.846+.127*UV.y;
			if(joint>=14) cloth*=.83+.24*abs(n.x);
			p=hand+palm*p;
			n=palm*n;
		}else{
			if(!phone) p=vec3(0.);
			surface_id=4;
			tile_uv=vec2(.5+13.5*p.x,(p.y+.016)*7.);
			p.x*=.91;
			p+=hand+vec3(-.025,.008,-.046);
			cloth=vec3(.054,.065,.09)+.09*step(.85,UV.y);
			flash=step(.73,UV.y)*smoothstep(.997,1.,sin(t*3.+phase*31.))*(.71+roar);
		}
	}else{
		vec3 knee=vec3(.132*side,-.035+.034*rise,-.364-.051*rise);
		vec3 thigh=hip+vec3(.089*side,0.,0.);
		vec3 foot=vec3(.138*side,-.325,-.455+.061*rise);
		vec3 top=normalize(knee-thigh);
		vec3 low=normalize(foot-knee);
		mat3 bone=frame(p.y<.25?top:(p.y>.75?low:top+low));
		p=(p.y<.25?thigh:(p.y>.75?foot:knee))+bone*vec3(p.x,0.,p.z);
		n=bone*n;
		cloth=vec3(.061,.083,.117)+vec3(.138,.151,.172)*energy;
		if(joint==13){
			p=foot+VERTEX;
			n=NORMAL;
			cloth=mix(vec3(.55,.54,.51),cloth,smoothstep(.03,.38,UV.y));
		}
	}
	if(joint<11 || joint>=14){
		p.yz=turn(-lean)*p.yz;
		n.yz=turn(-lean)*n.yz;
		p.xy=turn(shift)*p.xy;
		n.xy=turn(shift)*n.xy;
		p+=hip;
	}
	if(tunnels && abs(pos.z)<2.45 && abs(pos.x)>6. && abs(pos.x)<8.6) p.y-=9.;
	VERTEX=p;
	vec3 normal=normalize(mat3(MODEL_MATRIX)*n);
	vec3 eye=normalize(CAMERA_POSITION_WORLD-pos);
	float rim=1.-abs(dot(eye,normal));
	float ao=.28+.72*smoothstep(.03,.64,p.y);
	float sky=.51+.49*normal.y;
	float sun=max(0.,dot(normal,normalize(vec3(-.81,1.,.48))));
	vec3 light=vec3(.387,.455,.57)*(.61+sky*.77);
	edge=vec3(.023,.037,.063)*rim*rim;
	if(place==1 || place==3){
		float shade=1.-.49*smoothstep(8.4,10.,length(pos.xz));
		light=vec3(.675,.701,.788)*(.68+.62*sky)+vec3(.84,.683,.499)*sun*shade;
		edge+=vec3(.135,.115,.086)*sun*rim;
	}else{
		vec3 neon=mix(vec3(.13,.61,1.),vec3(1.,.227,.153),step(.0,sin(bank)));
		float sweep=smoothstep(.71,.99,sin(bank*.62+t*1.137));
		light=light*.93+vec3(.41,.364,.326)*(sweep*.62+.14)*sky+neon*(.19*roar+.111*swell);
		edge+=neon*rim*rim*(.092+.147*roar)+team*.054*roar;
	}
	if(studio){light=vec3(.74+.24*sky+.169*sun);edge=vec3(.041)*rim;}
	diffuse=cloth*light*ao;
	edge+=vec3(.68,.894,1.)*flash;
}
void fragment(){
	vec3 c=diffuse;
	if(surface_id==4){
		float lens=length((tile_uv-vec2(.747,.831))*vec2(.53,1.));
		c+=vec3(.16,.18,.21)*(1.-smoothstep(.033,.078,lens));
	}else if(surface_id==2){
		vec3 portrait=mix(texture(calm,tile_uv).rgb,texture(faces,tile_uv).rgb,expression);
		c*=mix(undertone,portrait,frontal);
	}else if(surface_id!=0){
		c*=mix(undertone,texture(apparel,tile_uv).rgb,smoothstep(.55,.69,frontal));
	}
	ALBEDO=c+edge;
}

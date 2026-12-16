shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D wardrobe : filter_linear_mipmap,repeat_disable;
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
varying flat vec2 cell;

// Align a cylinder with a moving bone. All positions are in seat space.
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
	float id=floor(seat.x*64.);
	cell=vec2(mod(id,8.),floor(id*.125));
	float rnd=seat.y;
	float tempo=seat.z;
	float phase=tempo*TAU;
	float style=floor(rnd*7.);
	float t=clock;
	vec3 pos=MODEL_MATRIX[3].xyz;
	float bank=pos.x*.63+pos.z*.46;
	float lag=seat.w*.213+.024*pos.y;
	float roar=smoothstep(.04+lag,.78+lag,cheer);
	float swell=.5+.5*sin(bank-3.5*t+pos.y*.94);
	float pulse=.5+.5*sin(phase+t*(4.4+3.1*tempo));
	float anticipation=smoothstep(.68,.987,sin(phase*3.+t*(1.+rnd)));
	float excitement=max(roar*(.53+.47*swell),anticipation*.62)+.061*pulse;
	float rise=smoothstep(.45+.44*rnd,1.23+lag*.69,cheer+.138*swell);
	rise*=.76+.24*tempo;
	float bounce=rise*(.22+.062*pulse)+.037*excitement*pulse;
	float nod=.052*sin(t*(2.+tempo*3.)+phase)+.098*excitement*pulse;
	float lean=.064+seat.w*.286+nod-.197*rise;
	float shift=.089*sin(t*(.87+tempo)+phase)+excitement*.082*sin(phase+t*4.);
	int joint=int(UV2.x+.5);
	float side=UV2.y;
	vec3 p=VERTEX;
	vec3 n=NORMAL;
	float width=.834+.193*rnd;
	vec3 shirts[10]=vec3[10](vec3(.09,.136,.19),vec3(.23,.41,.49),vec3(.68,.166,.113),
		vec3(.112,.192,.36),vec3(.158,.159,.18),vec3(.81,.784,.737),vec3(.24,.30,.34),
		vec3(.84,.515,.165),vec3(.135,.397,.337),vec3(.39,.156,.186));
	vec3 shirt=shirts[int(mod(id*7.+floor(tempo*23.),10.))]*(.72+.29*seat.w);
	vec3 skin=textureLod(wardrobe,(cell+vec2(.557,.593))*vec2(.125,.0625),1.).rgb;
	vec3 cloth=shirt;
	float flash=0.;
	surface_id=0;
	vec3 hip=vec3(0.,bounce,-.17*rise);
	if(joint<2){
		p.x*=width;
		if(joint==0) surface_id=1;
		else cloth=skin*.67;
	}else if(joint<6){
		bool cap=mod(id,5.)<.5;
		bool long_hair=mod(id,3.)<.5 && !cap;
		if(joint==2){
			surface_id=2;
			cloth=vec3(1.);
		}else if(joint==5){
			if(!long_hair) p=vec3(0.);
			cloth=textureLod(wardrobe,(cell+vec2(.5,.036))*vec2(.125,.0625),1.).rgb;
		}else{
			if(!cap) p=vec3(0.);
			cloth=shirt*.79;
		}
		p.x*=.91+.14*tempo;
		p.y*=.95+.086*rnd;
		if(joint==3 || joint==4) p.y+=.036;
		// Seat space X points across the row. Watch the exchange as it
		// moves off centre, with occasional glances at a corner or neighbour.
		vec2 look=normalize(focus-pos.xz+vec2(.0001));
		float bearing=dot(look,normalize(MODEL_MATRIX[0].xz));
		mat2 glance=turn(clamp(bearing,-.75,.75)+.132*sin(t*1.37+phase)+.094*sin(bank+t*2.7));
		mat2 tilt=turn(lean+nod+.04-.045*pos.y);
		p.yz=tilt*p.yz;
		n.yz=tilt*n.yz;
		p.xz=glance*p.xz;
		n.xz=glance*n.xz;
		p+=vec3(0.,.695,-.036);
	}else if(joint<11){
		vec3 shoulder=vec3(.187*side*width,.456,-.008);
		bool phone=style==1. && side>0.;
		float active=clamp(excitement+.23*anticipation,0.,1.);
		float lift=.5+.5*sin(phase+t*(5.6+tempo*2.23)+side*.34);
		vec3 hand=vec3(side*.136,-.278+.046*pulse,-.339);
		if(style==2. || style==4.){
			// Hands converge on the same beat, elbows remain apart.
			float clap=.5+.5*cos(t*(10.+tempo*6.)+phase);
			hand=mix(hand,vec3(side*(.039+.134*clap),.063+.189*active,-.356),
				smoothstep(.112,.43,active+.22*tempo));
		}else if(phone){
			hand=vec3(.189,.073+active*.182,-.357+.02*pulse);
		}else{
			float leading=step(0.,side*(tempo-.5));
			float pump=style==0.?active:active*(.21+.79*leading);
			if(style==5.) pump=.22+.78*pump;
			if(style==6.) pump*=.26;
			if(style==3. && leading>.5) hand=vec3(.109*side,.134,-.217);
			hand=mix(hand,vec3(side*(.27+.074*lift),.312+.164*lift,-.21),smoothstep(.119,.84,pump));
		}
		hand.y+=shoulder.y;
		vec3 arm=hand-shoulder;
		// Two fixed lengths and the outward pole of each elbow. No scaling
		// the arms when an excited fan transitions from sitting to cheering.
		float len=length(arm);
		vec3 axis=arm/len;
		float along=(len*len+.302*.302-.264*.264)/(2.*len);
		vec3 pole=vec3(side*.38,-1.,.51);
		vec3 elbow=shoulder+along*axis+normalize(pole-axis*dot(pole,axis))*sqrt(max(.0,.302*.302-along*along));
		mat3 upper=frame(elbow-shoulder);
		mat3 fore=frame(hand-elbow);
		cloth=skin;
		if(joint<=7){
			p=shoulder+upper*p;
			n=upper*n;
			if(joint==6 || mod(id,4.)<1.) cloth=shirt;
			if(joint==6) cloth*=mix(1.,.54,smoothstep(.76,.97,UV.y));
		}else if(joint==8){
			p=elbow+fore*p;
			n=fore*n;
			if(mod(id,4.)<1.) cloth=shirt*.92;
		}else if(joint==9){
			p=hand+fore*p;
			cloth*=.86+.13*sin(UV.y*26.);
			n=fore*n;
		}else{
			if(!phone) p=vec3(0.);
			p+=hand+vec3(0.,.021,-.054);
			cloth=vec3(.055,.058,.081);
			flash=step(.73,UV.y)*smoothstep(.997,1.,sin(t*3.+phase*31.))*(.71+roar);
		}
	}else{
		vec3 knee=vec3(.136*side,-.024,-.365);
		vec3 thigh=hip+vec3(.088*side,0.,0.);
		vec3 foot=vec3(.146*side,-.325,-.474);
		vec3 start=joint==11?thigh:foot;
		mat3 bone=frame(knee-start);
		p.y*=length(knee-start)/(joint==11?.391:.353);
		p=start+bone*p;
		n=bone*n;
		cloth=shirt*.13+vec3(.046,.063,.1);
		if(joint==13){
			p=foot+VERTEX;
			n=NORMAL;
			cloth=mix(vec3(.363,.347,.319),shirt*.46,smoothstep(.03,.38,UV.y));
		}
	}
	if(joint<11){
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
	edge=vec3(.036,.054,.091)*rim*rim;
	if(place==1 || place==3){
		float shade=1.-.49*smoothstep(8.4,10.,length(pos.xz));
		light=vec3(.426,.463,.532)*(.74+.52*sky)+vec3(.72,.557,.382)*sun*shade;
		edge+=vec3(.135,.115,.086)*sun*rim;
	}else{
		vec3 neon=mix(vec3(.13,.61,1.),vec3(1.,.227,.153),step(.0,sin(bank)));
		float sweep=smoothstep(.71,.99,sin(bank*.62+t*1.137));
		light=light*.58+vec3(.41,.364,.326)*(sweep*.62+.14)*sky+neon*(.19*roar+.111*swell);
		edge+=neon*rim*rim*(.092+.147*roar)+team*.054*roar;
	}
	if(studio){light=vec3(.74+.24*sky+.169*sun);edge=vec3(.041)*rim;}
	diffuse=cloth*light*ao;
	edge+=vec3(.68,.894,1.)*flash;
}
void fragment(){
	vec3 c=diffuse;
	if(surface_id>0){
		vec2 uv=(cell+vec2(.026)+vec2(UV.x,1.-UV.y)*.948)*vec2(.125,.0625);
		if(surface_id==1) uv.y+=.5;
		vec3 dye=texture(wardrobe,uv).rgb;
		if(surface_id==2) c*=dye;
		else c=c*dye.r+vec3(.237,.236,.214)*dye.g;
	}
	ALBEDO=c+edge;
}

shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform bool economy;
uniform int place;
uniform sampler2D grove : repeat_disable,filter_linear_mipmap;
uniform sampler2D pine : repeat_disable,filter_linear_mipmap;
uniform float clock;
uniform sampler2D finish_map : repeat_enable,filter_linear_mipmap;
uniform sampler2D shadow_map : repeat_disable,filter_nearest;
uniform sampler2D windows : repeat_enable,filter_linear_mipmap;
uniform sampler2D waterfront : repeat_enable,filter_linear_mipmap;
varying vec3 p;
varying vec3 n;
varying flat int kind;

void vertex(){
	kind=int(COLOR.a*16.+.5);
	p=VERTEX;
	n=NORMAL;
	if(kind==12 || kind==13){
		p.x+=.048*sin(clock*1.72+p.z*.921+p.x*.47)*max(.0,p.y*.145);
		VERTEX=p;
	}else if(kind==7){
		float wave=clock*3.4+p.x*2.7+p.z*1.6;
		p+=vec3(.18+.19*sin(wave),.046*cos(wave),.14*cos(wave*.82))*UV.y;
		VERTEX=p;
	}
}

float shadow(vec3 pos){
	vec2 uv=(pos.xz-pos.y*vec2(-.81,.48))/72.+.5;
	float z=pos.y+4.16;
	float a=step(texture(shadow_map,uv).r*31.875,z);
	if(!economy){
		vec2 b=vec2(.00039,0.);
		a=(a+step(texture(shadow_map,uv+b.xy).r*31.875,z)
			+step(texture(shadow_map,uv+b.yx).r*31.875,z))*.3333;
	}
	return a;
}

vec3 water(vec3 dir){
	vec2 uv=p.xz*vec2(.014,.075);
	vec2 ripple=texture(finish_map,uv+vec2(.011,-.042)*clock).rg-.5;
	ripple+=.51*(texture(finish_map,uv*vec2(4.,2.8)-vec2(.06,.029)*clock).br-.5);
	float ang=atan(dir.x,dir.z)/TAU+.5;
	float h=max(0.,dir.y*1.52);
	vec3 image=textureLod(waterfront,vec2(ang,clamp(h,.01,.99))+ripple*vec2(.018,.23),1.).rgb;
	return vec3(.008,.028,.046)+image*vec3(.89,.962,1.08)*(.91+ripple.x*1.82);
}

void fragment(){
	vec3 v=normalize(CAMERA_POSITION_WORLD-p);
	vec3 c=COLOR.rgb;
	vec3 normal=normalize(n);
	vec3 ray=reflect(-v,normal);
	if(kind==11){
		c=water(reflect(-v,vec3(0.,1.,0.)));
	}else if(place==2){
		float haze=smoothstep(42.,192.,length(p.xz));
		if(kind==9){
			vec2 coords=UV*vec2(.036,.024)+floor(COLOR.r*32.)*.071;
			vec3 facade=texture(windows,coords).rgb;
			vec3 reflected=mix(vec3(.055,.185,.35),vec3(.035,.044,.138),smoothstep(.0,.56,ray.y));
			vec3 lit=mix(vec3(.532,.863,1.),vec3(1.,.693,.37),smoothstep(.3,.73,facade.g));
			c=(c*.255+reflected*.38)*(.43+.61*facade.g)*(1.-.6*facade.r)+lit*facade.b*1.57;
			vec2 windows_grid=UV*vec2(.827,1.08);
			vec2 suite=floor(windows_grid);
			vec2 borders=abs(fract(windows_grid)-.5);
			float room=fract(52.982*fract(dot(suite,vec2(.06711,.005837))+COLOR.r));
			float field=1.-smoothstep(.286,.39,max(borders.x,borders.y*1.32));
			float lamps=smoothstep(.791,.986,room);
			c+=lit*field*lamps*.76*(1.-smoothstep(.34,.81,length(fwidth(windows_grid))));
			c+=vec3(.3,.074,.21)*smoothstep(.42,.93,room)*field*.32;
		}else if(kind==14){
			float a=atan(p.y-12.,-p.z-4.);
			c=mix(vec3(.122,.506,.996),vec3(.964,.178,.426),.5+.5*sin(a*3.+clock*.98));
			c+=vec3(.698,.844,.987)*pow(max(0.,cos(a*3.-clock*1.5)),5.);

		}else if(kind!=10){
			c=c*(.37+.24*abs(n.y)) + vec3(.068,.206,.37)*max(0.,n.y)+vec3(.091,.054,.13)*abs(n.z);
		}else if(c.g<.25 && p.y>9.){
			c*=.47+.53*smoothstep(-.8,.72,sin(clock*4.+p.x*.1));
		}
		c=mix(c,vec3(.281,.218,.441),haze*.55);
	}else{
		vec3 sun=normalize(vec3(-.81,1.,.48));
		float facing=max(0.,dot(normal,sun));
		float key=shadow(p+normal*.065)*facing;
		vec3 diff=texture(finish_map,UV*vec2(.43,.58)).rgb-.5;
		if(kind==12 || kind==13){
			vec4 leaf=texture(grove,UV);
			if(leaf.a<.42) discard;
			c=leaf.rgb/max(leaf.a,.48);
			key=.26+.26*key;
		}else if(kind==15){
			vec2 t=abs(fract(UV*vec2(6.4,5.7))-.5);
			float braid=abs(t.x+t.y-.42);
			c=mix(c*.58,vec3(.978,.628,.284),.84*(1.-smoothstep(.046,.131,braid)));
			c=mix(c,vec3(.16,.29,.238),1.-smoothstep(.084,.173,length(t)));
		}else if(kind==7){
			float crease=sin(UV.x*13.+clock*2.+p.x)*.104;
			c*=.853+crease+.094*sin(UV.x*21.+p.z*1.6);
			if(place==3){
				float border=smoothstep(.4,.462,max(abs(UV.x-.5),abs(UV.y-.5)));
				c*=1.-.24*border-.26*step(.61,sin(UV.y*62.))*step(.08,UV.x)*step(UV.x,.92);
			}
			key=.29+key*.42;
		}else if(kind==1){
			vec2 coord=UV*4.4;
			vec2 t=fract(coord)-.5;
			float fade=1.-smoothstep(.16,.62,length(fwidth(coord)));
			float flower=step(.24,abs(t.x*t.y)*5.+.14*cos(length(t)*31.));
			c=mix(c,vec3(.98,.92,.79),mix(.43,flower,fade)*.81);
		}else if(kind==2){
			vec2 wave=UV*vec2(6.7,4.7);
			float tile=sin(wave.x*TAU)*.19-.26*step(.91,fract(wave.y));
			c*=1.+tile*(1.-smoothstep(.18,.61,length(fwidth(wave))));
		}else if(kind==5){
			c*=.872+.122*cos(46.*UV.y+diff.x*1.6);
			c*=.91+.12*texture(finish_map,UV*vec2(.32,2.1)).g;
		}else if(kind==8){
			float branches=texture(pine,UV).r;
			if(branches<.14) discard;
			c*=.32+branches*1.41;
			key=.29*key+.13;
		}
		c*=1.+diff.x*.34+diff.z*.22;
		if(kind==0){
			vec2 coord=vec2(p.x+p.z,p.y);
			// Stone grime, awning pleats, sun-faded stucco.
			c*=.93+texture(finish_map,coord*vec2(.731,.206)).g*.14;
			if(place==1 && p.y>2.86 && max(abs(p.x),abs(p.z))<13.45){
				float cloth=cos((UV.x+.019*sin(UV.y*3.))*21.);
				c*=.91+.087*cloth;
			}
		}
		vec3 fill=mix(vec3(.4,.375,.385),vec3(.59,.684,.84),.5+.5*n.y);
		vec3 bounce=vec3(.119,.067,.028)*max(0.,-n.y);
		c*=fill+bounce+vec3(.72,.585,.365)*sqrt(key);
		if(kind==4){
			c+=vec3(.227,.34,.457)*smoothstep(-.04,.47,ray.y);
			c+=vec3(.13,.105,.067)*smoothstep(.37,.84,sin(p.x*.87+p.z*1.364));
		}else if(kind==6 || kind==3){
			c+=vec3(1.,.82,.52)*pow(max(0.,dot(ray,sun)),16.)*.72+vec3(.18)*max(0.,ray.y);
		}
		if(kind==10) c=COLOR.rgb*1.48;
		float depth=length(CAMERA_POSITION_WORLD-p);
		float fog=smoothstep(7.,47.,depth);
		c=mix(c,place==1 ? vec3(1.,.868,.719) : vec3(.672,.803,.886),fog*(place==1?.138:.474));
	}
	ALBEDO=c;
}

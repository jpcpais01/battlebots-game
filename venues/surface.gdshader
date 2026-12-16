shader_type spatial;
render_mode unshaded;
uniform int place;
uniform vec3 accent:source_color;
uniform vec2 procession;
uniform vec4 flash;
uniform vec3 flash_color;
uniform sampler2D finish_map : repeat_enable,filter_linear_mipmap;
uniform sampler2D shadow_map : repeat_disable,filter_nearest;
varying vec3 point;
void vertex(){point=VERTEX;}
float line(float d,float w){
	float a=clamp(fwidth(d)*.62,.001,.109);
	return 1.-smoothstep(w-a,w+a,abs(d));
}
void fragment(){
	vec2 p=point.xz;
	vec2 q=abs(p);
	float oct=max(max(q.x,q.y),dot(q,vec2(.70710678)));
	float r=length(p);
	float angle=atan(p.x,p.y);
	vec3 view=normalize(CAMERA_POSITION_WORLD-point);
	vec4 dust=texture(finish_map,p*.53)-.5;
	vec4 grain=texture(finish_map,p*.122)-.5;
	float patina=clamp(.86+grain.r*.56-dust.b*.66,.2,1.);
	float wear=dust.r*.36+grain.a*.37+dust.a*.44;
	float edge=smoothstep(3.,6.15,oct);
	vec3 c;
	if(place==1){
		// Dragged ochre sand, broken chalk registration and a tiled border.
		c=vec3(.817,.615,.378)*(1.+wear*.67);
		float groove=r+grain.b*.045+sin(angle*3.)*.063;
		c*=1.-line(fract(groove*2.7)-.5,.025)*.084;
		float petal=cos(8.*angle);
		float art=line(r-1.42,.032)+line(r-1.31,.011)+line(r-.86-.24*petal,.042);
		art+=line(r-.84+.23*petal,.018)+line(r-.36,.029);
		c=mix(c,vec3(.49,.184,.073),clamp(art,0.,1.)*patina*.66);
		float chalk=line(r-4.68,.041)+line(r-4.84,.022)+line(r-2.67,.022);
		c=mix(c,vec3(1.,.932,.794),chalk*patina);
		c=mix(c,vec3(.39,.156,.064),line(oct-5.69,.097)*.78);
		c+=vec3(.24,.23,.18)*line(oct-5.69,.051)*step(.36,cos(128.*angle));
	}else if(place==2){
		// Rain-dark composite panels with coloured reflections of the rails.
		vec2 uv=fract(p*vec2(.63,1.26)+.5)-.5;
		float joint=min(.5-abs(uv.x),.5-abs(uv.y));
		c=vec3(.106,.153,.232)*(.87+wear)+vec3(.056,.067,.09);
		c*=1.-.56*line(joint,.006);
		c+=vec3(.085,.132,.157)*line(joint-.014,.004);
		float wave=angle*4.+.55;
		vec3 light=mix(vec3(.03,.81,1.),vec3(.98,.096,.313),smoothstep(-.4,.4,cos(wave)));
		vec2 slope=-view.xz/max(.055,view.y);
		vec2 reflected=p+slope*.88+dust.rg*.51+grain.rg*.66;
		float glare=abs(length(reflected)-6.41);
		float stripe=1./(1.+glare*glare*2.23);
		float slick=clamp(.61+grain.g+.61*grain.a,.06,1.);
		c+=light*(.062+.61*stripe)*slick*(1.-view.y);
		c+=vec3(.172,.28,.417)*pow(max(0.,1.-view.y),4.)*slick;
		c+=light*(line(oct-5.62,.023)+line(oct-5.42,.049)*step(.34,cos(angle*128.)))*.89;
		c+=vec3(.33,.51,.62)*patina*(line(oct-1.14,.033)+line(oct-1.28,.012)+
				line(oct-2.99,.016)*step(-.8,cos(16.*angle)));
		c+=vec3(.319,.404,.46)*patina*line(abs(p.x)-.36+abs(p.y)*.67,.061)*step(abs(p.y),.57);
	}else{
		// Staggered timber boards and flush brass lotus inlay.
		float plank=floor(p.y*3.1);
		vec2 board=abs(fract(vec2(p.x*.317+plank*.431,p.y*3.1))-.5);
		float cut=min((.5-board.x)*3.15,(.5-board.y)*.323);
		vec3 timber=texture(finish_map,p*vec2(.076,.97)).rgb-.5;
		c=vec3(.527,.32,.201)*(.98+.086*sin(plank*2.54)+.33*timber.g+wear*.47);
		c*=1.-.62*line(cut,.003);
		c+=.079*line(cut-.011,.004);
		float arc=cos(angle*8.)*.31;
		float lotus=line(r-.95-arc,.043)+line(r-.95+arc,.027)+line(r-.43,.016)+line(r-1.48,.029);
		float frame=line(oct-4.86,.049)+line(oct-5.34,.04)+line(oct-5.11-.13*cos(angle*80.),.036);
		c=mix(c,vec3(.279,.096,.052),line(oct-5.11,.26)*.76);
		c=mix(c,vec3(.936,.69,.32),clamp(lotus+frame,0.,1.)*patina*.82);
		c+=vec3(.196,.245,.31)*(1.-view.y)*(.7+timber.g);
	}
	if(oct>6.07){
		// Different materials under the stands. Keep the entrances walkable.
		vec2 slab=abs(fract(p*1.72)-.5);
		float joint=line(max(slab.x,slab.y)-.5,.012);
		if(place==1){
			float wave=sin(p.x*3.1+sin(p.y*2.35)*1.44);
			c=mix(vec3(.79,.71,.62),vec3(.32,.273,.232),smoothstep(.44,.54,wave));
		}else if(place==2){
			c=vec3(.102,.156,.223)+vec3(.13,.76,.98)*line(oct-8.98,.039);
			c+=vec3(.208,.404,.66)*line(oct-6.49,.018)*step(.18,cos(128.*angle));
		}else{
			c=vec3(.61,.53,.44);
		}
		c*=1.+wear*.52-.31*joint;
	}
	if(place!=2){
		float h=texture(shadow_map,p/72.+.5).r;
		float sunlight=1.-smoothstep(.13,.15,h);
		c*=mix(vec3(.48,.555,.68),vec3(1.02,.985,.93),sunlight);
		c*=1.-.24*edge;
	}
	c*=1.-.33*smoothstep(5.68,6.12,oct);
	c+=accent*line(oct-5.92,.025);
	if(procession.x>0.){
		c+=vec3(.17,.317,.56)*exp(-abs(p.x+procession.x)*.91-p.y*p.y*.72);
		c+=vec3(.54,.18,.061)*exp(-abs(p.x-procession.y)*.91-p.y*p.y*.72);
	}
	vec3 hit=point-flash.xyz;
	c+=flash_color*(flash.w/(1.+2.5*dot(hit,hit)));
	ALBEDO=c;
}

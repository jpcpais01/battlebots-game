shader_type spatial;
render_mode unshaded;
global uniform bool economy;
uniform bool arena;
uniform vec4 flash;
uniform vec3 flash_color;
uniform sampler2D canvas_map : filter_linear_mipmap,repeat_disable;
uniform sampler2D finish_map : filter_linear_mipmap,repeat_enable;
uniform vec3 accent:source_color;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}

float pool(vec2 p,float width){
	return 1./(1.+width*dot(p,p));
}

void fragment(){
	vec2 p=wp.xz;
	float d=length(p);
	// Use a mip chain instead of high-frequency screen noise. Abrasion
	// broadens reflections and breaks up the rubber's satin coat.
	vec4 rubber=economy ? vec4(.5) : texture(finish_map,p*.58);
	float grain=rubber.r*.62+rubber.g*.38;
	float scuff=rubber.a-.5;
	vec3 view=normalize(CAMERA_POSITION_WORLD-wp);
	vec3 r=vec3(-view.x,view.y,-view.z);
	float gloss=(1.-view.y)*(1.-view.y);
	vec3 surface;
	if(!arena){
		// Project the circular work light and flanking strip lights onto
		// the brushed metal. View-dependent stretch increases at grazing angles.
		vec3 q=wp+r*(2.36+wp.z)/max(.06,-r.z);
		float ring=length(q.xy-vec2(0.,1.61))-2.22;
		float beam=abs(abs(q.x)-1.77);
		float smear=(grain-.5)*.064;
		float glint=pool(vec2(ring+smear,0.),37.)*.51+pool(vec2(beam+smear,0.),16.)*.48;
		vec3 floor_light=vec3(.39,.73,1.)*glint*gloss;
		surface=vec3(.036,.054,.084)+floor_light+vec3(.075,.118,.159)*pool(p,1.3);
		if(d<1.38){
			surface+=vec3(.042,.055,.064);
			float lathe=1.-smoothstep(.011,.026,fwidth(d));
			surface*=.92+lathe*.079*cos(d*270.);
			float rim=1.-smoothstep(.0,.026,abs(d-.982));
			surface*=1.-.46*rim;
			surface+=vec3(.047,.071,.085)*pool(vec2(d-.957,0.),2700.);
		}
		surface+=vec3(.94,.26,.06)*pool(vec2(abs(q.x)-2.51,0.),9.)*gloss*.43;
		surface*=.67+.55*grain+.39*scuff;
	}else{
		vec2 edge=abs(p);
		float oct=max(max(edge.x,edge.y),.70710678*(edge.x+edge.y));
		float mat=(rubber.b-.5)*.167+.32*scuff;
		surface=mix(vec3(.431,.455,.481),vec3(.016,.029,.057),smoothstep(.15,4.86,oct))*(.762+.41*grain+mat);
		float sweep=.5+.5*cos(p.x*1.23+p.y*.63+TIME*.48);
		surface+=accent*(.065+.21*sweep)*smoothstep(1.7,4.6,d);
		// Single atlas for pigmented rubber, league and maker screens,
		// tread abrasion and eight warm/cool contrasting corner marks.
		vec3 print_mask=texture(canvas_map,p*.1+.5).rgb;
		float enamel=max(0.,2.*print_mask.b-1.);
		float tread=max(0.,1.-print_mask.b*2.);
		float press=(1.-tread*.68)*(.91+.16*grain);
		surface*=1.-.72*print_mask.r*press;
		surface+=vec3(.33,.37,.398)*print_mask.g*press;
		surface=mix(surface,accent*1.16+.066,enamel*.76);
		surface*=1.-.195*tread;
		// Inlaid perimeter bands and recessed panel joins follow the cage.
		float trim=abs(oct-4.19);
		float edge_light=1.-smoothstep(.012,.036,trim);
		float inset=smoothstep(3.91,3.98,oct)*(1.-smoothstep(4.36,4.39,oct));
		surface*=1.-.41*inset;
		surface+=vec3(.11,.14,.16)*edge_light+accent*inset*.09;
		vec2 seam=abs(fract(p*.67+.5)-.5);
		float join=min(seam.x,seam.y);
		float aa=clamp(fwidth(join),.001,.09);
		surface*=1.-.39*(1.-smoothstep(.0,.006+aa,join))*.006/(.006+aa);
		surface+=.029*(1.-smoothstep(.0,.005+aa,abs(join-.009)));
		surface+=.106*exp(-abs(oct-3.59)*64.);
		surface*=1.-.32*smoothstep(3.92,4.12,oct);
		surface+=accent*.54*exp(-abs(oct-4.22)*125.);
		// Wide overhead key and a broken reflection of the LED cage rail.
		vec2 lamp=p+r.xz*4.4/max(.21,r.y);
		float bank=abs(length(lamp)-5.8);
		surface+=vec3(.64,.84,1.)*(.069+.082*grain)*pool(vec2(bank,0.),.57);
		if(!economy){
			// Project the LED fascia onto the octagonal floor along the
			// camera ray, then stretch the reflection away from the lamps.
			vec2 hit=p+r.xz*1.91/max(.13,r.y);
			vec2 rim_hit=abs(hit);
			float rail=max(max(rim_hit.x,rim_hit.y),.70710678*(rim_hit.x+rim_hit.y));
			float streak=pool(vec2(rail-4.85+(grain-.5)*.29,0.),4.7);
			float side=max(rim_hit.x,rim_hit.y)-.70710678*(rim_hit.x+rim_hit.y);
			vec3 corner=mix(vec3(1.,.218,.041),vec3(.097,.53,1.),smoothstep(-.32,.32,side));
			float spread=pool(vec2(rail-4.85,0.),.69);
			surface+=gloss*(.31+grain)*(.24*streak+.17*spread)*corner;
			// Reflected strike light follows the same clock as the live
			// armor, including recorded pauses and slow motion.
			if(flash.w>0.){
				vec3 delta=flash.xyz-wp;
				float dist2=dot(delta,delta)+.16;
				vec2 patch=delta.xz-r.xz*max(.0,delta.y)/max(.13,r.y);
				float bounce=pool(patch,3.8)*gloss;
				surface+=flash_color*flash.w*(.35/dist2+.76*bounce)*(.67+.66*grain);
			}
			// A soft light pool under each corner post.
			vec2 near_side=vec2(max(edge.x,edge.y),min(edge.x,edge.y));
			surface+=vec3(.135,.25,.44)*pool((near_side-vec2(4.21,1.77)),2.3);
		}
		// Falloff from the truss lights and soft reflection down the center.
		vec2 folded=vec2(max(edge.x,edge.y),min(edge.x,edge.y));
		vec2 bank_pos=vec2(oct,min(folded.y,.7071*(folded.x-folded.y)));
		float spot=pool((bank_pos-vec2(3.25,.84))*vec2(.65,1.19),2.3);
		surface+=vec3(.125,.174,.216)*spot;
		surface+=vec3(.065,.074,.084)*pool(p-vec2(-1.,.8),.74);
		float rim=abs(max(abs(r.x),abs(r.z))-.91);
		surface+=accent*gloss*.186*pool(vec2(rim,0.),113.)*(.43+.75*grain);
	}
	ALBEDO=surface;
}

shader_type spatial;
render_mode unshaded;
global uniform bool economy;
uniform float radius = 4.85;
uniform bool arena;
uniform float sway;
uniform vec2 procession;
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

// Fold eight banks onto a single wall. x is distance along the
// rail, y is distance out from centre and z selects tungsten lamps.
vec3 bank_frame(vec2 p){
	vec2 a=abs(p);
	float axis=max(a.x,a.y);
	float diag=(a.x+a.y)*.70710678;
	float crosswise=a.y>a.x ? p.x*sign(p.y) : -p.y*sign(p.x);
	float tangent=diag>axis ? (a.x-a.y)*sign(p.x*p.y)*.70710678 : crosswise;
	return vec3(tangent,max(axis,diag),smoothstep(-.23,.23,diag-axis));
}

vec3 lamp_color(float warm){
	return mix(vec3(.48,.757,1.),vec3(1.,.693,.393),warm);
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
		vec3 bank=bank_frame(p);
		float size_factor=4.85/radius;
		float oct=bank.y*size_factor;
		// Darken the edges of the platform beneath the apron. The
		// central softbox is warmer than the ambient fill from the stands.
		float shade=smoothstep(.15,4.91,oct);
		vec3 base=mix(vec3(.384,.399,.427),vec3(.034,.051,.081),shade);
		float mat=(rubber.b-.5)*.177+.43*scuff;
		surface=base*(.71+.53*grain+mat);
		surface+=vec3(.111,.088,.062)*pool((p-vec2(-.83,.32))*vec2(.79,1.),.61);
		surface+=accent*.096*smoothstep(1.7,4.6,d*size_factor);
		// Keep the narrow scuff trails and lettering in low-angle shots.
		vec3 print_mask=texture(canvas_map,p*size_factor*.1+.5,-.4).rgb;
		float enamel=max(0.,2.*print_mask.b-1.);
		float tread=max(0.,1.-print_mask.b*2.);
		float press=(1.-tread*.68)*(.91+.16*grain);
		surface*=1.-.78*print_mask.r*press;
		surface+=vec3(.35,.38,.406)*print_mask.g*press;
		surface=mix(surface,accent*1.16+.066,enamel*.76);
		surface*=1.-.33*tread;
		// Inlaid perimeter bands and recessed panel joins follow the cage.
		float trim=abs(oct-4.19);
		float edge_light=1.-smoothstep(.012,.036,trim);
		float inset=smoothstep(3.91,3.98,oct)*(1.-smoothstep(4.36,4.39,oct));
		surface*=1.-.41*inset;
		surface+=vec3(.11,.14,.16)*edge_light+accent*inset*.09;
		vec2 seam=abs(fract(p*.67+.5)-.5);
		float join=min(seam.x,seam.y);
		float aa=clamp(fwidth(join),.001,.09);
		surface*=1.-.53*(1.-smoothstep(.0,.006+aa,join))*.006/(.006+aa);
		surface+=.031*(1.-smoothstep(.0,.005+aa,abs(join-.009)));
		surface+=.092*exp(-abs(oct-3.59)*64.);
		surface*=1.-.32*smoothstep(3.92,4.12,oct);
		surface+=accent*.54*exp(-abs(oct-4.22)*125.);
		// Follow the paired lamps above each panel. Feather the pools
		// at the corners where the neighbouring banks overlap.
		float feather=1.-smoothstep(.25,.414,abs(bank.x)/max(.01,bank.y));
		float lateral=abs(bank.x-sway*feather)-.858;
		vec2 spot=vec2(lateral,(bank.y-radius+.76)*.59);
		vec3 light=lamp_color(bank.z);
		surface+=light*(.062+feather*.173)*pool(spot,3.16);
		// Project both lamp bars in the same frame as the corresponding
		// rails and posts. The weave scatters highlights on abraded patches.
		vec2 slope=r.xz/max(.13,r.y);
		vec3 lamps=bank_frame(p+slope*2.76);
		vec2 hotspot=vec2(abs(lamps.x)-1.52,lamps.y-radius-1.86);
		float sheen=(.34+gloss*.66)*(.65+.68*grain);
		surface+=lamp_color(lamps.z)*pool(hotspot*vec2(1.2,.46),1.72)*sheen*.265;
		if(!economy){
			float rough=(grain-.5)*.46+scuff*.34+(rubber.b-.5)*.103;
			float polish=clamp(.81+rough-.47*tread,.15,1.);
			// A fine core sits inside the broader reflection of the diffuser.
			surface+=lamp_color(lamps.z)*pool((hotspot+rough)*vec2(.85,.37),16.)*sheen*polish*.34;
			vec3 hit=bank_frame(p+slope*1.96);
			float rail=hit.y-radius;
			float streak=pool(vec2(rail+rough,0.),22.);
			float wash=pool(vec2(rail,0.),1.8);
			vec3 corner=mix(vec3(.097,.53,1.),vec3(1.,.218,.041),hit.z);
			surface+=sheen*(.235*streak*polish+.137*wash)*corner;
			// Color spill and occlusion where each post meets the apron.
			vec2 foot=vec2(abs(bank.x)-radius*.414214,bank.y-radius);
			surface+=light*pool(foot*vec2(1.4,.74),4.)*.111;
			surface*=1.-.68*pool(foot,23.);
			// Reflected strike light follows the same clock as the live
			// armor, including recorded pauses and slow motion.
			if(flash.w>0.){
				vec3 delta=flash.xyz-wp;
				float dist2=dot(delta,delta)+.16;
				vec2 bounce=delta.xz-slope*max(.0,delta.y);
				surface+=flash_color*flash.w*(.35/dist2+.76*pool(bounce,3.8)*gloss)*(.67+.66*grain);
			}
		}
		surface*=1.-.61*smoothstep(4.38,4.85,oct);
		if(procession.x>0.){
			vec2 local=vec2(abs(p.x)-(p.x<0.?procession.x:procession.y),p.y);
			vec3 tint=p.x<0.?vec3(.085,.62,1.):vec3(1.,.29,.052);
			surface+=tint*(.32*pool(local,1.64)+.19*pool(vec2(abs(p.y)-1.4,abs(p.x)-radius)*vec2(1.,.28),15.))*(.54+grain);
		}
	}
	ALBEDO=surface;
}

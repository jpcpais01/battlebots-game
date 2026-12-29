
// Square-root encoded radiance. An octahedral lookup replaces a live probe.
uniform sampler2D pressings : filter_linear_mipmap,repeat_disable;
uniform sampler2D wrap_map : filter_linear_mipmap,repeat_disable;
uniform vec3 wrap_light;
uniform vec4 wrap_tile = vec4(0.);
uniform sampler2D finish_map : filter_linear_mipmap,repeat_enable;
uniform sampler2D markings : filter_linear_mipmap,repeat_disable;
uniform sampler2D studio : filter_linear_mipmap,repeat_disable;
uniform vec4 flash; // world position and intensity
uniform vec3 flash_color;
uniform vec2 older_heat = vec2(0.);
#include "res://wear.gdshaderinc"
varying vec3 wp;
varying vec3 lp;
varying vec3 wn;
#ifdef OPEN_SEAMS
varying vec3 folded;
uniform mat4 cut_frame_a;
uniform mat4 cut_frame_b;
uniform vec4 cut_a;
uniform vec4 cut_b;

// Evaluate the opening in the same post-deformation coordinates as the
// physical sheet, wire and backing. Each puncture is local to one layer.
float opening(vec3 p, vec4 limits) {
	float u = (p.x + limits.x) / max(.001, limits.x + limits.y);
	float lip = 4. * u * (1.-u) * limits.w;
	float v = abs(p.y - p.x * limits.z);
	return max(v - .312 * lip, abs(p.z - .397) - .94);
}
#endif

global uniform bool economy;
global uniform bool summit_light;
global uniform int venue_light;
global uniform vec3 ring_lights;
const vec3 SUMMIT_KEY = vec3(-.349,.62,-.703);
global uniform vec3 room_light;
global uniform vec4 room_key;
global uniform mat4 room_fill;
global uniform float room_contrast;
#include "res://ar_field.gdshaderinc"
global uniform mat4 fighter_a;
global uniform mat4 fighter_b;
global uniform mat4 fighter_c;
global uniform mat4 fighter_d;
global uniform vec3 enamel_c;
global uniform vec3 enamel_d;
global uniform vec3 enamel_a;
global uniform vec3 enamel_b;
varying vec4 nearby;
varying float visibility;
const vec3 KEY=vec3(-.396,.867,.301);
vec3 arena_key(){
	return venue_light==1 || venue_light==3 ? normalize(vec3(-.81,1.,.48)) : KEY;
}

// Project the head, torso and gloves along the same key as the deck
// shadows. Penumbra grows with separation. A zero radius disables a hand.
float shadow(vec3 p,vec4 sphere,vec3 source){
	vec3 d=sphere.xyz-p;
	float h=dot(d,source);
	vec3 offset=d-source*h;
	float width=sphere.w+.39*max(0.,h);
	float axial=clamp((h-.008)*8.,0.,1.);
	float lateral=max(0.,1.-dot(offset,offset)/(.0001+width*width));
	return axial*lateral*sphere.w/(.001+sphere.w+.29*max(0.,h));
}

// Limit reflected paint to the local exchange. The studio map already
// integrates distant color, and a wide cone should not tint a rival
// ten metres away. Squared distance keeps this out of the pixel loop.
float paint_bounce(vec3 p, vec4 chest, vec3 ray){
	vec3 delta=chest.xyz-p;
	float local=1.-smoothstep(5.76,17.64,dot(delta,delta));
	return local*shadow(p,chest,ray);
}

float shade(vec3 p,mat4 body,vec3 source){
	float core=max(shadow(p,body[0],source),shadow(p,body[1],source));
	float guard=max(shadow(p,body[2],source),shadow(p,body[3],source));
	return max(core,guard);
}

void vertex(){
	lp=VERTEX;
	VERTEX=crushed(lp);
	flex_lead(VERTEX,NORMAL,UV);
#ifdef OPEN_SEAMS
	folded=VERTEX;
#endif
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=MODEL_NORMAL_MATRIX*NORMAL;
	vec3 source=summit_light ? SUMMIT_KEY : arena_key();
	if(room_key.w>0.) source=room_key.xyz;
	visibility=1.;
	if(fighter_a[0].w>0.) visibility-=.91*shade(wp,fighter_a,source);
	if(fighter_b[0].w>0.) visibility=min(visibility,1.-.91*shade(wp,fighter_b,source));
	if(fighter_c[0].w>0.) visibility=min(visibility,1.-.91*shade(wp,fighter_c,source));
	if(fighter_d[0].w>0.) visibility=min(visibility,1.-.91*shade(wp,fighter_d,source));
	// Reuse the torso volumes as broad local reflectors. Sample the
	// reflection cone per vertex. No additional render pass or probe.
	nearby=vec4(0.);
	if(!economy && (fighter_a[0].w>0. || fighter_b[0].w>0.)){
		vec3 ray=reflect(normalize(wp-CAMERA_POSITION_WORLD),normalize(wn));
		float a=paint_bounce(wp,fighter_a[0],ray);
		float b=paint_bounce(wp,fighter_b[0],ray);
		vec3 ink=enamel_a*a+enamel_b*b;
		float total=a+b;
		if(fighter_c[0].w>0.){
			float c=paint_bounce(wp,fighter_c[0],ray);
			float d=paint_bounce(wp,fighter_d[0],ray);
			ink+=enamel_c*c+enamel_d*d;
			total+=c+d;
		}
		nearby=vec4(ink/max(1.,total),min(1.,total));
	}
}

vec3 environment(vec3 d, float blur){
	d/=dot(abs(d),vec3(1.));
	vec2 uv=d.y<0. ? (1.-abs(d.zx))*sign(d.xz) : d.xz;
	vec3 enc=textureLod(studio,uv*.5+.5,blur).rgb;
	return enc*enc*8.;
}

// Project a reflection through the local lighting volume before sampling
// the radiance map. A row of lights slides over a stationary guard as the
// boxer steps or the lens moves. A single filtered fetch serves both LODs.
vec3 reflected_bank(vec3 p, vec3 r) {
	vec3 o = (p - vec3(0.,1.42,0.)) * .109;
	float k = dot(o, r);
	float dist = sqrt(max(.01, 1.-dot(o,o)+k*k))-k;
	return o + r * max(.08,dist);
}

// Lights at the gate and the narrow overhead back light are deliberately
// outside the main key. They pick out a turning shoulder in silhouette.
vec3 fringe(vec3 p, vec3 ray, float graze, float shine, float face) {
	float door = smoothstep(4.4,6.63,abs(p.x));
	vec3 amber = vec3(1.,.386,.163);
	vec3 blue = vec3(.157,.585,1.);
	vec3 bank = mix(blue,amber,smoothstep(-.73,.65,ray.x));
	float beam = ray.y - .39 + .02*p.y + .094*ring_lights.y;
	float panel = 1. / (1. + 44.*beam*beam);
	float light = (1.-.52*door)*panel*(.59+.24*ring_lights.z);
	vec3 out_light = bank*light*(.012+.061*shine+.275*graze);
	float edge = smoothstep(.08,.81,ray.y);
	out_light += vec3(.46,.694,1.)*edge*graze*(.21+.068*ring_lights.z);
	if(door>.001){
		vec3 gate = mix(blue,amber,step(0.,p.x));
		float bars = abs(ray.z) - .71;
		out_light += gate*door*(.164*graze+(.018+.28*shine)/(1.+72.*bars*bars));
		out_light += vec3(1.,.844,.63)*face*face*door*.011;
	}
	return out_light;
}

// Secondary factory finishes, evaluated in undeformed part space so the
// graphics stay registered through a swing, a dent and a replay rewind.
// One smooth pixel of filtering at the boundary of each enamel strip.
float stripe(float d, float width, float aa){
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}

vec3 livery(vec3 ink, vec3 p, float code, float aa){
	if(code<.42){
		// Forge: uninterrupted enamel jacket between dark compression rings.
		float d=p.y+.232+.17*p.z;
		float band=stripe(d,.082,aa);
		return mix(vec3(.23,.18,.16),ink,band);
	}
	if(code<.44){
		// Kite: a swept racing stripe with a fine parallel line on pearl.
		float d=p.z-.39*p.y-.06;
		float line=stripe(d,.033,aa)+stripe(d+.055,.006,aa);
		return mix(vec3(.882,.925,.914),ink,min(1.,line));
	}
	if(code<.46){
		// Bastion: a brass keyline bordering an angular shield chevron.
		float d=p.y+.38*abs(p.z)-.025;
		d+=p.y<-.16 ? .227 : 0.;
		float line=stripe(d,.034,aa);
		float keyline=stripe(d+.055,.008,aa);
		return mix(mix(vec3(.164,.197,.244),ink,line),vec3(.87,.69,.37),keyline);
	}
	// Vector: paired bright rails fade into the titanium at their pivots.
	float d=abs(p.y+.24);
	float fade=smoothstep(.026,.075,d)*(1.-smoothstep(.16,.219,d));
	return mix(vec3(.506,.467,.678),ink,fade);
}

void fragment(){
#ifdef OPEN_SEAMS
	float gap = opening((cut_frame_a * vec4(folded,1.)).xyz,cut_a);
	if(cut_b.w>.0) gap = min(gap,opening((cut_frame_b * vec4(folded,1.)).xyz,cut_b));
	if(gap < .0) discard;
#endif
	vec3 n=normalize(wn);
	if(dent.w>0.){
		vec3 slope=buckle(lp,dent,axis_grade,shear,scar_modes.x)*dot(n,mat3(MODEL_MATRIX)*axis_grade.xyz);
		if(prior_dent.w>0.) slope+=buckle(lp,prior_dent,prior_axis,prior_shear,scar_modes.y)*dot(n,mat3(MODEL_MATRIX)*prior_axis.xyz);
		if(deep_dent.w>0.) slope+=buckle(lp,deep_dent,deep_axis,deep_shear,scar_modes.z)*dot(n,mat3(MODEL_MATRIX)*deep_axis.xyz);
		// Tangential slope only. At a corner the struck bevel and the
		// adjacent panel retain their own orientation.
		vec3 change=MODEL_NORMAL_MATRIX*slope;
		n=normalize(n-change+n*dot(n,change));
	}
	// A single packed, mip-filtered surface sample per fragment. Use
	// object coordinates so brushed features stay put during articulation.
	vec2 work=vec2(lp.x+.713*lp.z,lp.y-.426*lp.z+.119*lp.x);
	vec4 finish=vec4(0.);
	float recess=0.;
	float lip=0.;
	vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
	n*=dot(n,v)<0. ? -1. : 1.;
	if(!economy){
		// Build the cotangent frame in the fragment so mirrored or bowed
		// shells can share one pressing. Fade subpixel tooling into paint.
		vec3 dx=dFdx(wp),dy=dFdy(wp);
		vec2 tx=dFdx(UV),ty=dFdy(UV);
		if(UV.x>1.0){
			vec4 stamp=textureGrad(pressings,UV-vec2(1.,0.),tx,ty);
			vec3 px=cross(dy,n),py=cross(n,dx);
			vec3 tangent=px*tx.x+py*ty.x;
			vec3 bitangent=px*tx.y+py*ty.y;
			float fade=1.-smoothstep(.011,.045,max(length(tx),length(ty)));
			vec2 slope=(stamp.rg-.502)*fade;
			vec3 tool=tangent*slope.x+bitangent*slope.y;
			float scale2=max(dot(tangent,tangent),dot(bitangent,bitangent));
			n=normalize(n+tool*inversesqrt(max(1.e-16,scale2))*.89);
			recess=stamp.b*fade;
			lip=max(0.,stamp.a-.063)*fade;
		}
		finish=texture(finish_map,work*2.35)-.5;
		vec3 brushed=mat3(MODEL_MATRIX)*vec3(finish.r+.57*finish.a,finish.g+finish.a,finish.b*.48);
		n=normalize(n+brushed*(.033+.039*step(.49,COLOR.a)));
	}
	vec3 r=reflect(-v,n);
	float facing=clamp(dot(n,v),0.,1.);
	float grazing=(1.-facing)*(1.-facing);
	float fresnel=grazing*grazing;
	// The paint code travels with the part. It survives color changes,
	// mirrored limbs, detached assemblies and the replay's damage cursor.
	vec3 pigment=COLOR.rgb;
	float code=COLOR.a;
	vec3 footprint=fwidth(lp);
	float filter_width=clamp(max(footprint.x,max(footprint.y,footprint.z))*.61,.0005,.046);
	if(wrap_tile.z<.5 && code>.4 && code<.49){
		pigment=livery(pigment,lp,code,filter_width);
		code=.20+2.*(code-.41);
	}
	// Apply the selected print to painted armor, side shells and factory
	// ceramics. Keep bearings, exposed wiring, labels and optics intact.
	// Derivatives before the repeat avoid visible seams and mip shimmer.
	vec2 print_pos=work*.92+vec2(.485,.531);
	vec2 footprint_uv=vec2(224./1024.,224./1280.);
	vec2 print_dx=dFdx(print_pos)*footprint_uv;
	vec2 print_dy=dFdy(print_pos)*footprint_uv;
	float gloss=0.;
	if(wrap_tile.z>.5 && ((code>.05 && code<.55) || (code>.64 && code<.73))){
		vec2 uv=(wrap_tile.xy*256.+16.+fract(print_pos)*224.)/vec2(1024.,1280.);
		vec3 coat=textureGrad(wrap_map,uv,print_dx,print_dy).rgb;
		// Leave mechanisms, factory graphite, heat-treated metal and
		// the hard shoulder rails exposed. Print only the enamel panels.
		if(code>.14 && code<.405){
			pigment=coat;
			gloss=wrap_tile.w;
		}else if(code>=.405 && code<.49){
			pigment=mix(vec3(.103,.133,.149),coat,.19);
			code=.27;
		}else{
			pigment=mix(pigment,coat,.24);
		}
	}
	float bare=step(.49,code);
	float paint=step(.14,code)-bare;
	float glass=step(.73,code);
	float ceramic=step(.35,code)-bare;
	float cast=bare-step(.55,code);
	float indigo=step(.64,code)-glass;
	float slate=step(.05,code)-step(.14,code);
	float powder=step(.18,code)-step(.22,code);
	float pearl=step(.22,code)-step(.26,code)+ceramic;
	float matte=step(.26,code)-step(.30,code)+slate;
	float anodized=step(.30,code)-step(.334,code)+indigo;
	float satin=step(.167,code)-step(.18,code);
	float enamel=step(.334,code)-step(.35,code);

	// UV2 holds wide and short-range visibility baked into the assembly.
	float cavity=clamp(1.-UV2.x*.55-UV2.y*.31,.18,1.);
	float grain=finish.r+.56*finish.g;
	float rough=3.62-1.11*paint-1.97*bare-.41*glass+1.26*cast
			+.27*powder+1.06*matte-.95*pearl-.59*anodized+.56*satin-.87*enamel;
	rough=clamp(rough-.91*gloss+grain*1.28-finish.a*.94+.73*recess-1.09*lip,.65,5.);
	// Widen the reflection cone where a single pixel covers a large arc
	// of a bevel or dent. Retain sharp softboxes on broad polished faces.
	vec3 dx=dFdx(n), dy=dFdy(n);
	float spread=min(1.,5.*(dot(dx,dx)+dot(dy,dy)));
	// Curvature drives both the width of the bank reflected off the
	// bevel and the prefilter for thin chrome details at fight distance.
	rough=min(5.,rough+spread*1.75);
	bool centre = ring_lights.x>.5 && room_key.w<=.0 && !summit_light && venue_light==0;
	vec3 reflected_ray = centre ? reflected_bank(wp,r) : r;
	vec3 spec=environment(reflected_ray,rough);
	float ar=room_key.w;
	// Follow the same light ray from each visible fragment to the measured
	// floor. Long shin panels and armor plates can cross a sharp sun boundary.
	float sunlit=1.;
	if(ar>0. && room_beam.w>.001){
		sunlit=ground_light(wp.xz+room_beam.xy*max(0.,wp.y));
	}
	vec3 source=summit_light ? SUMMIT_KEY : mix(arena_key(),room_key.xyz,ar);
	float key=max(0.,dot(n,source))*visibility*sunlit;
	float soft=max(0.,dot(n,vec3(.75,.16,.64)));
	vec3 c;
	if(economy){
		vec3 base=pigment*pigment;
		if(ar>0.){
			vec3 fill=room_fill[0].xyz;
			float k=room_fill[0].w;
			c=base*fill*(.28+.09*n.y+1.6*k*key)*(.54+.46*sunlit);
			c+=fill*(.032+fresnel*.29+spec*.08)*sunlit;
		}else{
			// Use the baked Eco cavities, including the piston wells, and
			// leave the expensive pressed normals and dynamic blockers off.
			float sky = clamp(n.y*.5+.5,0.,1.);
			vec3 fill = vec3(.033,.048,.077)+vec3(.115,.126,.159)*sky*sky;
			fill += vec3(.135,.211,.342)*soft*soft+.115*facing;
			c = base*(fill+vec3(1.,.866,.713)*key*1.22)*(1.-.51*bare);
			vec3 coat = mix(vec3(.029+.036*paint),base*.63+.022,bare);
			c += spec*mix(coat,vec3(.73),fresnel)*(1.-.48*matte);
			c += vec3(.147,.286,.463)*fresnel;
			c *= cavity*(.83+.17*cavity);
		}
	}else{
		float sky=clamp(n.y*.5+.5,0.,1.);
		vec3 illumination=vec3(0.);
		vec3 rim=vec3(0.);
		vec3 kick=vec3(0.);
		vec3 direct=vec3(1.,.853,.69);
		vec3 local_light=vec3(1.);
		vec3 bank=mix(vec3(-.407,.778,.479),room_key.xyz,ar);
		float bulb=max(0.,dot(r,bank));
		float lobe=bulb*bulb;
		lobe*=lobe;
		lobe*=lobe;
		// Once the AR estimate has settled, skip the staged arena lights.
		if(ar<1.){
			float edge=max(0.,dot(n,vec3(.55,.48,-.68)));
			float amber=max(0.,dot(n,vec3(-.86,.11,-.49)));
			vec3 ambient=mix(vec3(.021,.026,.043),vec3(.125,.152,.19),sky*sky);
			illumination=ambient*cavity+vec3(1.,.867,.737)*key*1.24
					+vec3(.212,.284,.365)*soft*soft;
			// A colored bank lights broad faces through their pigment.
			// Reserve the bright reflected stripe for glancing views.
			vec3 banks=vec3(.36,.60,.87)*edge*edge*edge*edge*edge
					+vec3(.84,.402,.195)*amber*amber*amber*amber*amber*amber;
			// Reflected floor fill falls away below the horizon. Keep
			// recesses readable without flattening downward-facing panels.
			illumination+=banks*.53+vec3(.173,.193,.237)*facing*(.32+.94*sky);
			rim=banks*(.025+1.18*grazing)+fresnel*vec3(.056,.114,.21);
			rim+=vec3(.28,.47,.68)*smoothstep(.80,.995,r.x)*(.046+grazing);
			kick=vec3(.35,.52,.71)*fresnel*edge*edge;
		}
		if(ar>0.){
			// Approximate broad reflections with the measured RGB sky gradient.
			// Polished metal gets a tighter image of the brightest source.
			vec3 sky_mean=room_fill[0].xyz;
			local_light=mix(local_light,sky_mean,ar);
			mat3 sky_slope=mat3(room_fill[1].xyz,room_fill[2].xyz,room_fill[3].xyz);
			float power=room_fill[0].w;
			vec3 lamp=vec3(room_fill[1].w,room_fill[2].w,room_fill[3].w)*power;
			direct=mix(direct,lamp*1.65*sunlit,ar);
			vec3 bounce=max(.16*sky_mean,sky_mean+sky_slope*n);
			vec3 diffuse=bounce*(.24+.14*sky-.13*power)*cavity;
			illumination=mix(illumination,diffuse*(.52+.48*sunlit)+lamp*key*1.86,ar);
			vec3 reflected=max(.08*sky_mean,sky_mean+(sky_slope*r)*(1.55-.16*rough));
			vec3 reflection=reflected*(.15+.46*max(0.,r.y))+lamp*lobe*sunlit*1.62;
			spec=mix(spec,(reflection+spec*.24*sky_mean)*(.49+.51*sunlit),ar);
			rim=mix(rim,sky_mean*fresnel*.14,ar);
			kick*=1.-ar;
		}
		// Reflected armor interrupts the studio image at close range.
		// Scale the return by the measured field in a tracked room.
		float strength=(.94-.09*rough)*sunlit;
		spec=spec*(1.-nearby.a*strength)+(.092*nearby.a+nearby.rgb*.86)*strength*local_light;
		vec3 albedo=mix(pigment,vec3(.72,.76,.8),lip*.84);
		float composite=1.-step(.05,code);
		albedo*=1.+grain*(.21+.21*cast-.11*pearl)+finish.b*(composite*.86+slate*.39);
		// Direct paint and conductive metal have different reflection tints.
		vec3 substrate=albedo*albedo;
		c=substrate*illumination*(1.-bare*.72-.214*pearl-.18*satin-.11*enamel);
		vec3 f0=mix(vec3(.032+paint*.055+pearl*.041),substrate*.87+.022,bare);
		f0=mix(f0,vec3(.072,.124,.198),glass);
		f0+=satin*vec3(.084,.046,.023)+enamel*vec3(.017,.051,.07);
		// On anodized rails the colored oxide filters the reflection
		// twice. Keep the violet color shift on the exposed titanium.
		f0+=anodized*mix(albedo*albedo*.21,vec3(.124,.041,.27),indigo)*(1.-facing);
		vec3 tint=mix(vec3(1.),albedo,paint*.56+cast*.51+.33*(anodized-indigo));
		c+=spec*mix(f0*tint,vec3(.79),fresnel)*(1.-matte*.48)*(.32+.68*visibility);
		// Window reflections retain the metal's tint. Painted faces
		// reflect a neutral clear layer over their colored base.
		float strip=smoothstep(.57,.84,r.y)*(1.-smoothstep(.85,.96,r.y));
		vec3 finish_tint=mix(vec3(1.),albedo,(bare-glass)*.78+.36*satin);
		c+=vec3(.59,.82,1.)*strip*visibility*finish_tint*(.034+.21*bare+.052*slate)*(1.-ar);
		c+=rim;
		c+=vec3(.035,.094,.16)*pearl*fresnel+mix(albedo*albedo*.32,vec3(.065,.021,.19),indigo)*anodized*(1.-facing);
		// Anisotropic return on brushed alloy. Project the brush direction
		// into the surface, then widen the bank along that axis. Where
		// the axis meets the normal the lobe naturally becomes circular.
		vec3 brush=MODEL_MATRIX[1].xyz;
		float grain_axis=dot(r-bank,brush-n*dot(n,brush));
		float rolled=(bare-glass-cast)+satin;
		float width=min(1.,bulb+.37*grain_axis*grain_axis*rolled);
		width*=width;
		width*=width;
		width*=width;
		float coat=clamp(1.11-.213*rough,.12,.97);
		float hot=lobe*lobe;
		float gleam=mix(hot*hot*hot*hot,hot*.22,spread);
		vec3 reflection=finish_tint*width*(.046+.28*rolled)*(1.-.6*spread);
		reflection+=mix(finish_tint,vec3(1.),paint)*gleam*coat*(1.55-.9*rolled);
		c+=reflection*direct*visibility;
		// Turn milled panel edges into polished metal on the lit edge
		// only. A seam under the guard should stay in shadow.
		c*=cavity*(.49+.51*visibility)*(1.-.95*recess);
		c+=lip*(spec*.19+vec3(.12,.16,.22)*key)*visibility;
		// Narrow, cool kick along the silhouette, including dark underframes.
		c+=kick;
		c+=max(0.,finish.a)*(.19+key)*vec3(.29,.34,.41);
	}
	if(centre){
		float shine = clamp(1.13-.245*rough,.1,.91);
		vec3 strip = fringe(wp,reflected_ray,grazing,shine,facing);
		c += strip*cavity*(.37+.63*visibility)*(1.-.65*matte-.18*cast)*(1.-.79*recess);
	}
	if(gloss>.5){
		// Iridescent enamel catches a restrained secondary edge in motion.
		vec3 pearl_tint=mix(pigment.brg,pigment,smoothstep(.72,.98,gloss));
		c+=(pearl_tint*pearl_tint)*gloss*(.024+grazing*.15)*sunlit;
	}
	if(ar>0. && room_beam.w>.001){
		// Bring out the sunlit clearcoat even on dark metal. Keep optical
		// emitters and the later impact flash independent of room shade.
		// Reflected floor light remains visible when the camera reports
		// only ambient tint. It cannot provide a reliable shadow bearing.
		float bounce=room_contrast*sunlit*(.032+.046*max(0.,-n.y)+.018*grazing);
		c+=bounce*(.43+.75*pigment)*vec3(1.,.945,.862);
		float sun=room_fill[0].w * visibility * sunlit;
		vec3 hue=vec3(room_fill[1].w,room_fill[2].w,room_fill[3].w);
		c+=sun*room_contrast*hue*(.025+.15*max(0.,dot(n,source)))*(.62+pigment*.46);
	}
	c=sqrt(max(c,vec3(0.)));
	c*=.53+.47*smoothstep(-.04,.42,wp.y);
	c=c*1.135-.043;
	if(COLOR.a>.92){
		// Curved light pipes fall off towards their sides.
		c=COLOR.rgb*(.71+.42*facing)+vec3(.1,.12,.13)*facing*facing;
	}else if(COLOR.a>.87){
		// Dark concentric iris, warm emitter, optical coating and catchlight.
		vec2 q=UV*2.-1.;
		float d=length(q);
		float aa=clamp(fwidth(d),.045,.44);
		float led=1.-smoothstep(.38-aa,.38+aa,d);
		float halo=1.-smoothstep(.012,.086+aa,abs(d-.74));
		vec2 glint=q-vec2(-.26,.36);
		c=vec3(.025,.038,.06)+vec3(.94,.99,1.)*led*.78+COLOR.rgb*(led*1.81+halo*1.22+.47/(1.+12.*d*d))
			+vec3(.09,.16,.21)*smoothstep(.58,.98,d)
			+vec3(.91,.97,1.)*(1.-smoothstep(.0,.049,dot(glint,glint)));
	}else if(COLOR.a>.83){
		c=texture(markings,UV).rgb*(.69+.41*key+.18*soft)+spec*.044;
	}
	if(wrap_tile.z>.5 && COLOR.a>.87){
		float light=max(c.r,max(c.g,c.b));
		c=mix(c,wrap_light*min(light,1.18)+vec3(.08)*min(light*light,1.6),.82);
	}
	if(dent.w>0.){
		float brittle=max(ceramic,glass);
		if(deep_dent.w>0.) c=scuff(c,lp,deep_dent,deep_axis,deep_shear,spec,key,older_heat.y,brittle,scar_modes.z);
		if(prior_dent.w>0.) c=scuff(c,lp,prior_dent,prior_axis,prior_shear,spec,key,older_heat.x,brittle,scar_modes.y);
		c=scuff(c,lp,dent,axis_grade,shear,spec,key,residual_heat,brittle,scar_modes.x);
	}
#ifdef OPEN_SEAMS
	// Compression blackens the trough. A narrow edge of freshly sheared
	// steel remains visible even after all stored heat has dissipated.
	c*=.32+.68*smoothstep(.04,.31,gap);
	c+=vec3(.39,.42,.49)*(1.-smoothstep(.0,.049,gap));
#endif
	if(venue_light==1 || venue_light==3){
		vec3 ground=venue_light==1?vec3(.96,.61,.31):vec3(.68,.35,.18);
		vec3 sky=venue_light==1?vec3(.56,.78,1.):vec3(.69,.85,1.);
		vec3 daylight=mix(ground,sky,smoothstep(-.33,.16,r.y));
		float sheen=pow(max(0.,dot(r,source)),36.);
		c=c*vec3(1.05,1.015,.97)+daylight*(.082+.18*fresnel+.066*bare)+vec3(1.,.87,.57)*sheen*.7;
	}else if(venue_light==2){
		vec3 neon=mix(vec3(1.,.08,.27),vec3(.03,.78,1.),smoothstep(-.34,.34,r.x));
		float rail=max(0.,1.-abs(r.y+.16)*3.);
		c=c*vec3(.92,.958,1.04)+neon*(.21*fresnel+.23*rail*rail*(.38+.62*bare));
	}else if(summit_light){
		float horizon=smoothstep(-.24,.21,r.y);
		vec3 daylight=mix(vec3(.21,.32,.41),vec3(.62,.85,1.),horizon);
		float sheen=pow(max(0.,dot(r,SUMMIT_KEY)),28.);
		c=c*vec3(1.04,1.02,.98)+daylight*(.045+.15*fresnel+.066*bare)+vec3(1.,.69,.32)*sheen*.66;
	}
	vec3 delta=flash.xyz-wp;
	// Only the plates facing a nearby impact catch its strongest light.
	float range2=.14+dot(delta,delta);
	float incidence=max(0.,dot(delta,n))*inversesqrt(range2);
	c+=flash_color*(flash.w/(range2*range2))*(.048+.21*incidence);
	// Soft rolloff preserves contour highlights in the mobile LDR framebuffer.
	c*=room_light;
	vec3 shoulder=max(c-.79,vec3(0));
	c=min(c,vec3(.79))+shoulder/(1.+shoulder*4.74);
	ALBEDO=c;
}

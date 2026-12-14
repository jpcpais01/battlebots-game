shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D finish_map : filter_linear_mipmap, repeat_enable;
uniform vec4 flash;
uniform vec3 flash_color;
uniform float beat;
global uniform bool economy;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
float line(float d,float w,float aa){
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}
void fragment(){
	vec2 p = wp.xz;
	float r = length(p);
	float a = atan(p.y,p.x);
	float aa = max(.0015,length(fwidth(p))*.48);
	float oct = max(max(abs(p.x),abs(p.y)),(abs(p.x)+abs(p.y))*.707107);
	vec4 g = texture(finish_map, p*.52);
	vec2 seam = abs(fract((p+.75)/1.5)-.5)*1.5;
	float edge = min(seam.x,seam.y);
	float panel = fract(dot(floor((p+.75)/1.5),vec2(.37,.72)));
	vec3 c = mix(vec3(.274,.37,.45),vec3(.43,.525,.6),panel*.20+.54);
	c *= .92 + g.r*.08 + g.g*.064;
	c *= 1.-.49*line(edge,.005,aa)+.16*line(edge-.016,.005,aa);
	c *= 1.-.39*line(length(abs(seam-.674)),.019,aa);
	vec3 eye = normalize(CAMERA_POSITION_WORLD-wp);
	vec3 sun = normalize(vec3(-.94,.39,-.35));
	float spec = max(0.,dot(normalize(eye+sun),vec3(0.,1.,0.)));
	c += vec3(.54,.39,.22)*pow(spec,14.)*(.44+g.r*.48);
	c += vec3(.27,.29,.30)*pow(max(0.,1.-eye.y),3.);
	// Flush graphite landing plates with countersunk locks. Reuse the
	// joint coordinates to avoid another surface texture or mesh pass.
	float slot = max(abs(seam.x-.564)-.081,abs(seam.y-.686)-.012);
	float recess = 1.-smoothstep(-aa,aa,slot);
	c *= 1.-recess*.65;
	c += vec3(.16,.19,.21)*line(edge-.025,.004,aa)*(.32+.68*panel);
	float inlay = line(r-2.95,.148,aa)+line(oct-7.31,.261,aa);
	c *= 1.-.49*inlay;
	c += vec3(.111,.145,.16)*line(r-2.78,.008,aa);
	float lane = line(oct-7.91,.191,aa)+line(oct-6.93,.035,aa);
	c = mix(c,vec3(.084,.139,.184),lane);
	float ticks = abs(fract(a*(144./TAU)+.5)-.5);
	float dial = line(r-2.85,.012,aa)+line(r-3.04,.008,aa);
	dial += line(r-2.94,.052,aa)*line(ticks,.119,aa*6.);
	dial += line(r-6.05,.014,aa) + line(oct-7.52,.013,aa);
	vec2 fold = vec2(abs(p.x),p.y);
	float wing = fold.y - fold.x*.51;
	float logo = line(wing+.32,.114,aa)*step(fold.x,1.31);
	logo += line(wing-.043,.088,aa)*step(fold.x,.83);
	c = mix(c, vec3(.85,.91,.92),clamp(dial*.65+logo*.6,0.,1.)*(.64+.35*g.g));
	float band = line(oct-7.29,.064,aa)+line(oct-7.13,.011,aa);
	c = mix(c,vec3(1.,.51,.163),band*(.79+.18*g.r));
	c += vec3(.37,.86,1.)*line(oct-7.93,.023,aa)*(.49+.35*sin(beat*3.+a*8.));
	// Four radial approach guides, inset amber markers at either end.
	vec2 q = vec2(min(abs(p.x),abs(p.y)),max(abs(p.x),abs(p.y)));
	float approach = smoothstep(3.12,3.2,q.y)*(1.-smoothstep(6.6,6.7,q.y));
	float mark = line(q.x-.273,.022,aa)*approach;
	c = mix(c,vec3(.87,.91,.94),mark*.63);
	float chevron = line(abs(q.y-4.91)+q.x*.54-1.42,.066,aa);
	c = mix(c,vec3(1.,.53,.174),chevron*(1.-smoothstep(.19,.21,q.x)));
	vec3 delta=wp-flash.xyz;
	c+=flash_color*flash.w/(.35+dot(delta,delta));
	ALBEDO = c;
}

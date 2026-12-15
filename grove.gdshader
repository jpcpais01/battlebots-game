shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

global uniform bool economy;
uniform float wind_time;
uniform sampler2D fibres : filter_linear_mipmap,repeat_enable;
varying vec3 world;
varying vec3 facing;

void vertex() {
	// Trunk and crown move together. Blades ripple toward their tips.
	float high = smoothstep(.44,2.4,VERTEX.y);
	float gust = sin(VERTEX.x*.98 + VERTEX.z*.4 + wind_time*1.52);
	float blade = smoothstep(.34,.48,COLOR.a);
	float flex = sin(2.38*wind_time+VERTEX.z*3.1+VERTEX.x*1.6);
	VERTEX.xz += vec2(.065,.037)*gust*high + vec2(.021,.008)*flex*smoothstep(.04,.77,VERTEX.y);
	VERTEX.y += (.035*high*blade+.009)*flex*smoothstep(.08,.38,VERTEX.y);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing = MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD-world);
	vec3 n = normalize(facing);
	if(dot(n,v)<0.) n=-n;
	vec3 sun = normalize(vec3(-.72,.92,.35));
	float key = dot(n,sun);
	float lit = max(0.,key);
	float spec = max(0.,dot(n,normalize(sun+v)));
	float kind = COLOR.a;
	float t = UV.y;
	float u = abs(UV.x);
	float fleck = texture(fibres,world.xy*.68 + world.z*vec2(.34,.48)).b;
	float stripe = sin(world.x*3.3+world.y*7.9+world.z*4.8);
	float light = smoothstep(-.53,.61,stripe+.68*(fleck-.5));
	vec3 col = COLOR.rgb;
	if(kind<.16){
		vec3 bark = texture(fibres,vec2(UV.x*1.6,t*1.9)).rgb;
		float ring = fract(t*32.+.39*bark.g+.08*sin(UV.x*12.56+t*11.));
		float scar = smoothstep(.66,.93,ring)-smoothstep(.0,.125,ring);
		float value = .78+.48*(bark.r-.5)+.57*(bark.g-.5)+.225*scar;
		col *= vec3(.57,.60,.68)+lit*(.67+.55*light);
		// Backlight rakes across the raised edges of old leaf scars.
		float glint = smoothstep(.34,.95,1.-dot(v,n))*(.32+.68*light);
		col += vec3(.42,.27,.15)*glint*(.85+.9*scar);
		col *= value*(.48+.52*smoothstep(.0,.68,world.y))*(1.-.49*smoothstep(1.9,2.68,world.y));
	}else if(kind<.32){
		col *= (.48+.28*fleck+.33*n.y+.35*lit);
	}else if(kind<.68){
		// Thin leaves transmit warm light from the back and pick up
		// reflected turquoise light from the water on their undersides.
		float back = max(0.,-key);
		float shade = .54+.46*light;
		float ao = smoothstep(.01,.78,world.y);
		float rim = smoothstep(.76,1.,u);
		vec3 light_color = vec3(.30,.48,.56)+vec3(.78,.66,.42)*lit*shade;
		light_color += vec3(.59,.43,.09)*back + vec3(.21,.17,.08)*rim;
		col *= light_color*(.5+.5*ao)*(.76+.22*t+.19*fleck);
		if(kind<.53){
			float line = 1.-smoothstep(.016,.043+fwidth(u),u);
			float rib = sin(t*107.-u*8.);
			col *= 1.+.065*rib*(1.-smoothstep(.01,.05,fwidth(t)))+.12*n.y;
			col += vec3(.192,.189,.044)*line*ao;
		}
		if(!economy) col+=vec3(.27,.29,.26)*pow(spec,29.)*shade*ao;
	}else if(kind<.89){
		bool white = kind>.77;
		vec3 throat = white ? vec3(1.,.57,.026) : vec3(.41,.013,.082);
		vec3 edge = white ? vec3(1.,.995,.924) : vec3(1.,.53,.36);
		col = mix(throat,col,smoothstep(.05,.69,t));
		col = mix(col,edge,.49*smoothstep(.63,1.,t)+.19*u);
		float streak = cos(23.*u+3.*t);
		col *= (.93+.085*fleck+.045*streak)*(.68+.29*lit+.2*t+.09*n.y);
		// Warm light passing through thin, fluted petal edges.
		float vein = smoothstep(.54,1.,streak)*(.74+.26*fleck);
		float falloff = smoothstep(.31,.98,t);
		col += vec3(.138,.061,.025)*vein*falloff;
		col += vec3(.26,.119,.06)*light*falloff*(.79+.21*u);
	}
	ALBEDO=col;
}

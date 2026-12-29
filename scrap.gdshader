shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D studio : filter_linear_mipmap,repeat_disable;
global uniform vec3 room_light;
global uniform vec4 room_key;
global uniform int venue_light;
global uniform bool summit_light;
varying vec3 normal_world;
varying vec3 reflected;
varying vec2 heat;

void vertex() {
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 view = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - CAMERA_POSITION_WORLD;
	reflected = reflect(normalize(view),normal_world);
	heat = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 d = reflected / max(.001,dot(abs(reflected),vec3(1.)));
	vec2 u = d.y < 0. ? (1.-abs(d.zx))*sign(d.xz) : d.xz;
	vec3 sky = textureLod(studio,u*.5+.5,2.1).rgb;
	vec3 sun = venue_light == 1 || venue_light == 3 ? vec3(-.59,.73,.35) : vec3(-.396,.867,.301);
	if(summit_light) sun = vec3(-.349,.62,-.703);
	if(room_key.w>0.) sun = room_key.xyz;
	float key = max(0.,dot(normal_world,sun));
	float bare = step(.5,UV.x);
	float lip = bare * (1.-step(1.5,UV.x));
	vec3 face = mix(COLOR.rgb,vec3(.24,.275,.31),bare);
	vec3 paint = face*(.35+.68*key)+sky*sky*(.82+bare*2.7)+vec3(.32,.33,.36)*lip;
	vec3 hot = mix(vec3(1.,.232,.026),vec3(.07,.53,1.),heat.y);
	ALBEDO = paint*room_light+hot*heat.x*(.18+lip*.95);
}

shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D clouds : repeat_enable,filter_linear_mipmap;
uniform sampler2D ridge : source_color, repeat_enable,filter_linear_mipmap;
uniform int place;
uniform float clock;
varying vec3 ray;
void vertex(){ray=VERTEX;}
void fragment(){
	vec3 d=normalize(ray);
	float a=atan(d.x,-d.z);
	float h=d.y/max(.001,length(d.xz));
	float y=max(0.,d.y);
	vec3 sky;
	float sun=max(0.,dot(d,normalize(vec3(-.81,1.,.48))));
	if(place==3){
		vec2 uv=vec2(a/TAU+.168,clamp(.576-h*.68,.003,.997));
		uv.x+=clock*.00051*smoothstep(.15,.55,h);
		sky=textureLod(ridge,uv,.12).rgb;
		sky=mix((sky-vec3(.64,.71,.74))*1.28+vec3(.61,.72,.82),vec3(.094,.324,.558),smoothstep(.69,.94,h));
		sky+=vec3(.98,.716,.327)*pow(sun,22.);
	}else{
		bool night=place==2;
		vec3 low=night?vec3(.374,.312,.519):vec3(1.,.921,.756);
		vec3 high=night?vec3(.009,.021,.081):vec3(.056,.443,.768);
		sky=mix(low,high,1.-exp(-y*(night?6.6:2.9)));
		vec2 uv=d.xz/(y+.1)*.067+clock*vec2(.001,.00041);
		float vapor=texture(clouds,uv).r;
		sky+=vec3(.78,.84,.91)*vapor*(night?.066:.29);
		if(night){
			float moon=max(0.,dot(d,normalize(vec3(.36,.411,-1.))));
			sky+=vec3(.437,.642,1.)*(.31*pow(moon,151.)+1.6*smoothstep(.99944,.99958,moon));
		}else{
			sky+=vec3(1.,.858,.521)*(.64*pow(sun,9.)+pow(sun,122.));
		}
	}
	ALBEDO=sky;
}

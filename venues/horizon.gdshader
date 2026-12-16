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
		vec2 uv=vec2(a/TAU+.039,clamp((.811-1.42*h)/1.07,.003,.997));
		uv.x+=sin(clock*.093)*.003*smoothstep(.64,.83,h);
		sky=textureLod(ridge,uv,.12).rgb;
		sky=mix(sky*vec3(.901,.96,1.04)+vec3(.029,.013,.024),vec3(.094,.324,.558),smoothstep(.69,.94,h));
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

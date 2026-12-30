shader_type sky;
uniform vec3 zenith : source_color = vec3(0.2,0.36,0.62);
uniform vec3 horizon : source_color = vec3(0.8,0.7,0.6);
uniform vec3 glow : source_color = vec3(1.0,0.6,0.3);
uniform vec3 cloud_lit : source_color = vec3(1.0,0.85,0.7);
uniform vec3 cloud_dark : source_color = vec3(0.45,0.46,0.52);
uniform vec3 sun_dir = vec3(-1.0,0.2,0.0);
uniform float cover = 0.4;
uniform float energy = 1.0;
uniform float sun_up = 1.0;
uniform float stars = 0.0;
uniform vec3 haze : source_color = vec3(0.5); uniform float haze_e = 0.4; uniform float far_woods = 1.0;
uniform vec2 drift = vec2(0.004,0.001);
float hash(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y); }
float fbm(vec2 p, int n){ float a=0.5,s=0.0; for(int i=0;i<n;i++){ s+=a*vn(p); p=mat2(vec2(1.6,1.2),vec2(-1.2,1.6))*p; a*=0.5; } return s; }
void sky(){
	vec3 d = EYEDIR; float h = max(d.y,0.0); vec3 s = normalize(sun_dir);
	float az = max(dot(normalize(d.xz+vec2(1e-5)), normalize(s.xz+vec2(1e-5))),0.0);
	vec3 c = mix(horizon, zenith, 1.0-exp(-h*4.2));
	float low = exp(-h*7.0);
	c = mix(c, glow, low*(0.25+0.65*pow(az,3.0))*0.75);
	float m = max(dot(d,s),0.0);
	c += glow*(0.55*pow(m,10.0)*0.5 + 0.8*pow(m,90.0))*sun_up;
	if(!AT_CUBEMAP_PASS){ c += vec3(1.0,0.86,0.66)*9.0*smoothstep(0.99985,0.99994,m)*sun_up; }
	if(stars>0.0&&!AT_CUBEMAP_PASS&&d.y>0.02){ vec3 g = floor(d*190.0); float q = fract(sin(dot(g,vec3(12.9898,78.233,37.719)))*43758.5453); vec3 f = fract(d*190.0)-0.5; c += vec3(0.85,0.9,1.0)*smoothstep(0.9965,1.0,q)*smoothstep(0.32,0.0,length(f))*stars*1.6*smoothstep(0.02,0.25,d.y); }
	if(d.y > 0.0){
		vec2 p = d.xz/(d.y+0.10)*0.62 + drift*TIME;
		int o = AT_CUBEMAP_PASS ? 3 : 6;
		vec2 q = p*vec2(1.0,1.9);                      // stretched, like evening bands
		float n = fbm(q+fbm(q*0.7,3)*0.8, o);
		float fine = AT_CUBEMAP_PASS ? 0.0 : (fbm(q*5.3+vec2(n*2.0,0.0),4)-0.47)*0.30; float dn = smoothstep(1.0-cover, 1.0-cover+0.20, n*1.35+fine);
		float n2 = AT_CUBEMAP_PASS ? n : fbm(q+fbm(q*0.7,3)*0.8 - s.xz*0.10, 4);
		float lit = clamp(0.45+(n-n2)*3.2+0.35*pow(az,2.0),0.0,1.0);
		vec3 cl = mix(cloud_dark, cloud_lit, clamp(lit+fine*0.9,0.0,1.0)); cl += cloud_lit*(1.0-dn)*dn*4.0*(0.10+0.55*pow(m,6.0))*sun_up;
		c = mix(c, cl, dn*0.88*smoothstep(0.015,0.16,d.y));
	} else { c = mix(horizon*0.5, AT_CUBEMAP_PASS ? dot(horizon,vec3(0.33))*vec3(0.42,0.29,0.18)*(0.6+0.9*sun_up) : vec3(0.05,0.04,0.03), clamp(-d.y*5.0,0.0,1.0)); }
	c *= energy;
	// between the farthest trunks you see more woods in the haze, never a strip of bare sky
	if(!AT_CUBEMAP_PASS) c = mix(c, haze*haze_e, smoothstep(0.075,0.020,d.y)*far_woods);
	COLOR = c;
}

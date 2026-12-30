shader_type spatial;
render_mode cull_back;
// Tea-coloured swamp water: dark, nearly still, full of sky
uniform sampler2D feel : repeat_disable, filter_linear;
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float murk = 1.0;
uniform vec3 haze : source_color = vec3(0.5); uniform float haze_e = 0.4; uniform vec3 sky_lo = vec3(0.5); uniform vec3 sky_hi = vec3(0.3); uniform vec3 wood_c = vec3(0.060,0.066,0.036);
global uniform vec4 wind_vec;
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform float land_size = 512.0;
uniform vec3 eye_at;
vec2 fold(vec2 u){ u = abs(u); return 1.0-abs(1.0-u); }
// how much sky a spot under the trees can see: the floor of thick woods is far darker than the sky above it
float shelter(vec3 w, float up){ vec2 c = textureLod(canopy, fold(w.xz/land_size+0.5), 0.0).rg; return (1.0-0.55*c.r*smoothstep(19.0,2.0,up))*(1.0-0.45*c.g*smoothstep(3.6,0.2,up)); }
varying vec3 wp; varying float occ;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y); }
float rip(vec2 p){ float t = TIME*0.35; return vn(p*1.3+vec2(t,t*0.6))*0.5+vn(p*3.1-vec2(t*0.8,t))*0.28+vn(p*8.0+t*1.6)*0.10; }
void vertex(){ wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; occ = shelter(wp,0.0); }
void fragment(){
	vec2 u = fold(wp.xz/land_size+0.5); float d = texture(feel,u).r*2.0; float e = 0.08, w = (0.010+0.035*length(wind_vec.xz)*0.25)*mix(0.35,1.0,1.0-textureLod(canopy,u,0.0).r)*exp(-length(VERTEX)*0.012);
	float h = rip(wp.xz); vec3 n = normalize(vec3((h-rip(wp.xz+vec2(e,0.0)))*w/e*6.0,1.0,(h-rip(wp.xz+vec2(0.0,e)))*w/e*6.0));
	vec3 bed = texture(litter,wp.xz/2.6).rgb*vec3(0.20,0.13,0.07); vec3 col = mix(bed, vec3(0.013,0.010,0.006), smoothstep(0.02,0.32,d)*murk);
	// leaves and needles caught on the surface, gathered near the edges
	vec4 lf = texture(litter,wp.xz/2.2+0.31); float fl = smoothstep(0.62,0.74,vn(wp.xz*3.4)*0.62+vn(wp.xz*0.35)*0.30+0.24*smoothstep(0.30,0.0,d))*step(0.45,lf.a);
	// under the trees the water mirrors dark trunks and needles, with the sky only in the gaps
	float roof = textureLod(canopy,u,1.0).r; vec2 rv = (wp.xz-eye_at.xz); float look = clamp(length(rv)/max(eye_at.y-wp.y,0.3)*0.11,0.0,1.0); vec2 up = u+normalize(rv+vec2(0.001))*0.020*(1.0+2.0*look); roof = max(roof, textureLod(canopy,fold(up),1.0).r);
	// low over the water you see the far bank and its trees upside down; the sky comes back only as you look down steeply, or in the gaps between trunks
	float rr = length(rv), high = max(eye_at.y-wp.y,0.3)/max(rr,0.5); float an = atan(rv.x,rv.y); float gap = 0.0;
	float open_ = 1.0-smoothstep(0.03,0.30,roof); float sky = mix(gap*mix(0.05,0.34,open_), 1.0, smoothstep(0.24,0.60,high)*mix(0.35,1.0,open_)); float shore = smoothstep(0.0,0.16,d);
	float f = pow(1.0-clamp(dot(normalize(VIEW),normalize(mat3(VIEW_MATRIX)*vec3(0.0,1.0,0.0))),0.0,1.0),3.0); col += mix(vec3(0.030,0.026,0.016),vec3(0.022,0.030,0.014),vn(vec2(an*30.0,rr*0.2)))*(0.35+f)*(1.0-sky);
	// which way the mirrored line of sight goes, broken up by the ripples, and what stands there: trunks, then crowns, then sky
	vec3 vw = normalize((INV_VIEW_MATRIX*vec4(-VIEW,0.0)).xyz); vec2 fw = normalize(vw.xz+vec2(1e-4)); vec2 sd = vec2(-fw.y,fw.x);          // ripples stretch a reflection up and down far more than sideways
	float az = atan(vw.x,vw.z)+dot(n.xz,sd)*0.10, ev = max(-vw.y/max(length(vw.xz),0.05)-dot(n.xz,fw)*0.9,0.004);
	float ax = az*(1.0+0.0*rr), crown = 0.42+0.45*roof+0.22*vn(vec2(ax*9.0,2.0))+0.12*vn(vec2(ax*27.0,5.0))+0.05*vn(vec2(ax*90.0,8.0)); float top_ = smoothstep(crown+0.28,crown-0.16,ev);
	float trunks = smoothstep(0.56,0.70,vn(vec2(ax*64.0,1.0))*0.7+vn(vec2(ax*23.0,4.0))*0.3), lace = vn(vec2(ax*70.0,ev*26.0))*0.65+vn(vec2(ax*190.0,ev*60.0))*0.35;
	vec3 back = mix(haze*haze_e, wood_c*haze_e*2.0, 0.74)*mix(1.0,0.45,roof), crownc = wood_c*haze_e*(0.75+0.9*lace); vec3 wd = mix(mix(back,wood_c*haze_e*0.45,trunks), crownc, smoothstep(crown*0.38,crown*0.62,ev+0.05*(lace-0.5)));
	wd = mix(wd, sky_hi, 0.45*smoothstep(0.55,0.85,lace)*smoothstep(crown*0.55,crown,ev)); vec3 mir = mix(mix(sky_lo,sky_hi,smoothstep(0.15,1.1,ev))*0.62, wd, top_);
	float fr = 0.03+0.97*pow(1.0-clamp(-vw.y,0.0,1.0),5.0); fr = mix(fr,0.02,fl)*mix(0.35,1.0,shore); EMISSION = mir*fr*(1.0-fl*0.9)*mix(0.75,1.0,occ);
	col *= mix(0.42,0.62,1.0-smoothstep(0.02,0.25,d)); col += vec3(0.034,0.020,0.009)*smoothstep(0.02,0.30,d)*(1.0-0.5*roof); ALBEDO = mix(col,lf.rgb*0.55,fl); ROUGHNESS = mix(mix(0.55,0.05,shore),0.75,fl); SPECULAR = mix(0.12*mix(0.25,1.0,shore),0.2,fl); METALLIC = 0.0;
	NORMAL = normalize(mat3(VIEW_MATRIX)*mix(n,vec3(0.0,1.0,0.0),fl)); AO = mix(occ,1.0,0.35); AO_LIGHT_AFFECT = 0.0;
}

shader_type spatial;
// Antler: stained dark down in the grooves and round the burr from rubbing trees, worn pale and smooth on the tips
#include "res://deer/light.gdshaderinc"
varying vec3 cm; varying vec4 mark;      // centimetres from the burr; sky, how worn, how pearled, a fresh break
void vertex(){ cm = CUSTOM0.xyz; mark = COLOR; vec3 w = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; occ = shelter(w,1.4); sunny = sun_through(w,1.4,-(VIEW_MATRIX*vec4(w,1.0)).z); }
float hash3(vec3 p){ p = fract(p*0.1031); p += dot(p,p.zyx+31.32); return fract((p.x+p.y)*p.z); }
float vnoise(vec3 p){ vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(hash3(i),hash3(i+vec3(1,0,0)),f.x),mix(hash3(i+vec3(0,1,0)),hash3(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash3(i+vec3(0,0,1)),hash3(i+vec3(1,0,1)),f.x),mix(hash3(i+vec3(0,1,1)),hash3(i+vec3(1,1,1)),f.x),f.y),f.z); }
float fbm(vec3 p){ return 0.5*vnoise(p)+0.25*vnoise(p*2.03+7.1)+0.125*vnoise(p*4.1+3.7)+0.0625*vnoise(p*8.3+1.9); }
// little round beads, no two alike: how tall the nearest one stands here
float beads(vec3 p, float many){ vec3 c = floor(p); float h = 0.0; for(int i=-1;i<2;i++) for(int j=-1;j<2;j++) for(int k=-1;k<2;k++){ vec3 g = c+vec3(ivec3(i,j,k)); float a = hash3(g+3.1); vec3 d = p-g-0.15-0.7*vec3(a,hash3(g+17.3),hash3(g+41.7)); float r = mix(0.28,0.62,hash3(g+9.7)), s = max(0.0,1.0-dot(d,d)/(r*r)); h = max(h,step(hash3(g+71.9),many)*r*s*(2.0-s)); } return h; }
void fragment(){
	NORMAL = facing(NORMAL); vec4 by = clamp(mark,0.0,1.0);      // light.gdshaderinc says why
	float tip = by.g, rough = by.b, px = length(fwidth(cm)), fine = 1.0-ss(0.04,0.14,px), mid = 1.0-ss(0.12,0.45,px), big = 1.0-ss(0.35,1.10,px);      // each kind of detail goes before it is smaller than a dot of the picture
	float g = vnoise(cm*vec3(5.5,1.1,5.5)*0.55+vnoise(cm*0.6)*3.0), f = fbm(cm*1.5), grain = vnoise(cm*22.0), bead = rough>0.02&&mid>0.0 ? beads(cm*2.1,clamp(rough*1.1,0.0,0.85))*ss(0.0,0.25,rough) : 0.0;
	float h = ((g*0.55*big+f*0.7*mid)*(1.0-tip*0.85)*0.055+bead*0.105*mid+grain*0.012*fine)*0.01*(1.0-by.a);
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), r1 = cross(dy,NORMAL), r2 = cross(NORMAL,dx); float det = dot(dx,r1); vec3 s = sign(det)*(dFdx(h)*r1+dFdy(h)*r2)*0.9/max(abs(det),1e-12); NORMAL = facing(normalize(NORMAL-s*min(1.0,1.0/max(length(s),1e-4))));
	vec3 base = mix(vec3(0.105,0.058,0.028),vec3(0.315,0.205,0.115),ss(0.25,0.85,g*0.6+f*0.7)), c = mix(base,vec3(0.47,0.385,0.27),ss(0.18,0.86,tip+0.16*(f-0.5)));
	c = mix(c,c*mix(0.62,1.0,ss(0.02,0.38,bead)),rough*mid); c *= mix(1.0,0.80,rough); c *= mix(0.36,1.0,pow(by.r,1.4))*(0.86+0.28*mix(0.5,grain,fine)); c = mix(c,vec3(0.50,0.43,0.32)*(0.8+0.3*grain),by.a); c = whole(c*sun_*vec3(0.88,0.85,0.78));
	ALBEDO = c; ROUGHNESS = mix(0.66,0.38,tip); SPECULAR = 0.32; AO = clamp(occ,0.0,1.0)*by.r; AO_LIGHT_AFFECT = 0.25; EMISSION = sky_fill(c,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y)*by.r; }
void light(){ float a = ATTENUATION*(LIGHT_IS_DIRECTIONAL ? clamp(sunny,0.0,1.0) : 1.0), nl = max(dot(NORMAL,LIGHT),0.0); vec3 sun = LIGHT_COLOR*a/PI, h = normalize(VIEW+LIGHT); float nh = clamp(dot(NORMAL,h),0.0,1.0), nv = max(dot(NORMAL,VIEW),0.02), r = max(ROUGHNESS*ROUGHNESS,0.002), r2 = r*r, q = nh*nh*(r2-1.0)+1.0, fr = pow(1.0-clamp(dot(LIGHT,h),0.0,1.0),5.0);
	DIFFUSE_LIGHT += whole(sun*nl); SPECULAR_LIGHT += glint(sun*nl*SPECULAR_AMOUNT*(r2/(q*q))*(0.5/mix(2.0*nl*nv,nl+nv,r))*(1.0+20.0*fr)*0.035,1.1); }

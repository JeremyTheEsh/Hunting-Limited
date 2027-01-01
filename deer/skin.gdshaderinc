// His skin, hooves and eyes. Close up the hairs of hair.gdshader stand on it and it is only the dark between them; farther off it is his whole coat.
#include "res://deer/light.gdshaderinc"
#include "res://deer/coat.gdshaderinc"
#include "res://deer/fur.gdshaderinc"
uniform float furry = 0.0;                        // how much of his coat is being drawn as hairs, 0 to 1
uniform float lid = 0.0;                          // how far shut his eyes are
uniform vec3 eye_at = vec3(0.0495,1.1366,0.4150); // where his left eye goes in the sculpture's head
varying flat int kind; varying vec3 rest; varying vec4 about; varying vec3 paint_;      // skin, eye, lid or hoof; the spot in the sculpture; sky, bareness, ear; colour
const mat3 AXES = mat3(vec3(-0.4061385,-0.2365118,0.8826742),vec3(0.0923089,-0.9716034,-0.2178669),vec3(0.9091373,-0.0070054,0.4164376));      // his left eye: along the lids, across them, and out of it

void vertex(){
	// CUSTOM0: which way it faces and its hair lies. 1: which way it faces on a doe, how long the hair, how bare. 2: what a doe's neck takes off, and what it is. 3: its bones
	vec4 d = CUSTOM2, col = COLOR, par = vec4(CUSTOM1.z,0.0,0.0,CUSTOM1.w), nd = CUSTOM0; kind = int(d.w*3.0+0.5);
	ivec4 b = clamp(ivec4(CUSTOM3*255.0+0.5),ivec4(0),ivec4(38)); vec4 w = vec4(UV,UV2), r0, r1, r2; vec3 p = VERTEX, n = unfold(nd.xy), t = unfold(nd.zw); rest = p; vec2 of_ = parts(b,w);
	float ear = 0.0; for(int i=0;i<4;i++) if(b[i]>9&&b[i]<14) ear += w[i];
	if(kind==1||kind==2){
		float s = p.x<0.0?-1.0:1.0; mat3 A = mat3(AXES[0]*vec3(1.0,s,s),AXES[1]*vec3(s,1.0,1.0),AXES[2]*vec3(s,1.0,1.0)); vec3 l = (p-vec3(EYE.x*s,EYE.yz))*A; n = n*A;
		if(kind==2){ float a = -1.35+lid*1.42; mat3 R = mat3(vec3(1.0,0.0,0.0),vec3(0.0,cos(a),sin(a)),vec3(0.0,-sin(a),cos(a))); l = R*l; n = R*n; }
		rest = l; p = vec3(eye_at.x*s,eye_at.yz)+A*l*(1.0+build_b.x); n = A*n; t = A[0];
	} else if(kind==0){
		float k = mix(build_a.x,build_a.y,of_.x); p = soft(p+(d.xyz*255.0-127.5)/127.0*bend*k,of_.x,of_.y); n = normalize(mix(n,unfold(CUSTOM1.xy),k)); p += n*swell(rest);
		p += n*(1.0-furry)*par.x*0.024;      // where no hairs are drawn, the skin is as thick as his coat, and a raised tail as broad as its hairs would be
		if(b.x>13&&b.x<17){ float bare_ = 1.0-furry, along = clamp((-0.70-rest.z)/0.17,0.0,1.0); p.x *= 1.0+bare_*(flare*1.45*sm(0.0,0.40,along)*sm(1.12,0.46,along)+(1.0-flare)*0.35*sm(0.1,0.5,along)); p += vec3(0.0,-0.78,-0.63)*bare_*mix(0.100,0.060,flare)*sm(0.25,1.0,along); }
		if(IN_SHADOW_PASS) p -= n*(0.002+0.006*max(of_.x-ear,of_.y));      // his shadow is cast from just under the hair, or he would be speckled with it himself
		paint_ = tucked(lit(mix(paint(col.rgb,rest,of_.x),CREAM,pied(rest))),b.x); }
	hold(b,w,r0,r1,r2); VERTEX = vec3(dot(r0,vec4(p,1.0)),dot(r1,vec4(p,1.0)),dot(r2,vec4(p,1.0)));
	NORMAL = normalize(vec3(dot(cross(r1.xyz,r2.xyz),n),dot(cross(r2.xyz,r0.xyz),n),dot(cross(r0.xyz,r1.xyz),n))); strand = (MODELVIEW_MATRIX*vec4(dot(r0.xyz,t),dot(r1.xyz,t),dot(r2.xyz,t),0.0)).xyz;
	about = vec4(col.a,par.a,ear,0.0); vec3 at_ = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; occ = shelter(at_,VERTEX.y); sunny = sun_through(at_,VERTEX.y,-(VIEW_MATRIX*vec4(at_,1.0)).z);
}

float hash3(vec3 p){ p = fract(p*0.1031); p += dot(p,p.zyx+31.32); return fract((p.x+p.y)*p.z); }
float vnoise(vec3 p){ vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(hash3(i),hash3(i+vec3(1,0,0)),f.x),mix(hash3(i+vec3(0,1,0)),hash3(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash3(i+vec3(0,0,1)),hash3(i+vec3(1,0,1)),f.x),mix(hash3(i+vec3(0,1,1)),hash3(i+vec3(1,1,1)),f.x),f.y),f.z); }
// the tiny domes of the nose leather
vec2 cell(vec3 p){ vec3 i = floor(p), f = fract(p); float a = 9.0, b = 9.0; for(int x=-1;x<2;x++) for(int y=-1;y<2;y++) for(int z=-1;z<2;z++){ vec3 g = vec3(ivec3(x,y,z)), r = g+vec3(hash3(i+g),hash3(i+g+7.0),hash3(i+g+13.0))-f; float d = dot(r,r); if(d<a){ b = a; a = d; } else if(d<b) b = d; } return vec2(sqrt(a),sqrt(b)); }

void fragment(){
	NORMAL = facing(NORMAL); vec4 by = clamp(about,0.0,1.0); float open_ = clamp(occ,0.0,1.0);      // light.gdshaderinc says why
	vec3 up_ = (INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz; float ao = by.x; tuft = vec4(0.0); BACKLIGHT = vec3(0.0); SPECULAR = 0.1; AO_LIGHT_AFFECT = 0.25;
	if(kind==0){
#ifdef TORN
		if(bitten(rest)) discard;
#endif
		vec3 c = clamp(paint_,0.0,1.0)*mix(1.0,0.68,furry)*sun_; float bare = ss(0.35,0.75,by.y), px = length(fwidth(rest)); tuft = vec4(mix(0.68,0.34,furry),furry,1.0-furry,1.0-bare);
		AO = open_*under(up_.y)*mix(ao,mix(ao*ao,ao,0.65),furry)*mix(0.856,0.70,furry); ROUGHNESS = 0.9;
		if(bare>0.01){      // the nose is pebbled and wet, the skin round the eye is plain
			float rim = ss(0.052,0.038,length(vec3(abs(rest.x),rest.yz)-EYE)); vec2 k = cell(rest*620.0); float b = ss(0.0,0.55,k.y-k.x), near = clamp(1.6-px*4200.0,0.0,0.8)*(1.0-rim); b = mix(0.6,b,min(1.0,near*2.0)); vec3 q = dFdx(VERTEX), r = dFdy(VERTEX), r1 = cross(r,NORMAL), r2 = cross(NORMAL,q); float det = dot(q,r1);
			NORMAL = normalize(mix(NORMAL,normalize(NORMAL-sign(det)*(dFdx(b)*r1+dFdy(b)*r2)*0.00010/max(abs(det),1e-12)),near));
			c = mix(c,(c*mix(0.30,0.62,b)+0.001)*(1.0-0.15*rim),bare); AO = mix(AO,open_*ao,bare); ROUGHNESS = mix(ROUGHNESS,mix(mix(0.42,0.26,vnoise(rest*160.0)),0.62,rim),bare); SPECULAR = mix(0.1,0.55*(0.4+0.6*b)*(1.0-0.75*rim),bare); if(bare>=0.5) tuft.x = 0.065*(0.4+0.6*b)*(1.0-0.8*rim); }
		ALBEDO = c; BACKLIGHT = c*by.z*0.25; EMISSION = sky_fill(c,up_.y)*AO/max(open_,0.01);
	} else if(kind==3){
		vec3 p = rest*100.0; float h = p.y+p.z*0.42, ring = vnoise(vec3(h*3.2,p.x*0.5,p.z*0.3)), gr = vnoise(p*vec3(6.0,1.1,2.0)); vec3 c = mix(vec3(0.013,0.011,0.010),vec3(0.050,0.040,0.032),ring*0.55+gr*0.35); c = mix(c,vec3(0.095,0.078,0.060),ss(1.4,0.0,p.y)*0.55*vnoise(p*2.6+4.0))*sun_*1.4;
		ALBEDO = c; AO = open_*ao*0.8; ROUGHNESS = 0.48; SPECULAR = 0.4; tuft.x = 0.02*ao; EMISSION = sky_fill(c,up_.y)*ao;
	} else if(kind==1){
		// dark, wet, and always holding a spark of sky. x runs along the lids, z looks out of the eye
		vec3 l = normalize(rest); float a = acos(clamp(l.z,-1.0,1.0)); vec2 q = l.xy*a/max(length(l.xy),1e-4); float r = length(q), th = atan(q.y,abs(q.x)<1e-5?1e-5:q.x), fib = vnoise(vec3(cos(th)*9.0,sin(th)*9.0,r*7.0))*0.6+vnoise(vec3(cos(th)*23.0,sin(th)*23.0,r*3.0))*0.4;
		float pup = ss(1.18,0.86,pow(abs(q.x)/0.56,2.6)+pow(abs(q.y)/0.32,2.6)); vec3 iris = mix(mix(vec3(0.014,0.007,0.004),vec3(0.050,0.024,0.011),fib*ss(0.95,0.45,r)),vec3(0.006,0.006,0.010),pup);
		vec3 c = mix(iris,mix(vec3(0.030,0.020,0.017),vec3(0.085,0.066,0.056),ss(1.02,1.5,r)),ss(0.90,1.02,r)); c *= (1.0-0.75*ss(0.80,0.92,r)*ss(1.06,0.94,r))*sun_; float in_ = mix(0.12,1.0,ss(0.72,0.30,q.y+0.16*q.x*q.x)*ss(-0.80,-0.46,q.y));
		vec3 m = (INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.0)).xyz; float f = 0.030+0.55*pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.2), sky = ss(-0.25,0.7,m.y), spark = ss(0.955,0.985,dot(reflect(-VIEW,NORMAL),normalize(vec3(0.22,0.52,0.83))));
		float lit_ = ss(1.12,0.86,r); in_ *= mix(0.35,1.0,lit_); ALBEDO = c*in_; AO = open_*in_; ROUGHNESS = mix(0.45,0.10,lit_); SPECULAR = 0.10*lit_; tuft.x = 0.045*lit_*in_; EMISSION = max(fill,vec3(0.10))*(vec3(0.95,1.0,1.10)*(sky*sky*f*0.7+0.008*sky)+vec3(1.3)*spark*0.7)*in_*in_*mix(0.45,1.0,open_)+c*fill*0.3;
	} else {
		float e = ss(-0.0016,0.0004,rest.y); vec3 c = mix(vec3(0.010,0.008,0.007),vec3(0.40,0.34,0.27)*look_a.rgb,ss(0.0,0.55,e))*(0.8+0.4*vnoise(rest*vec3(2600.0,900.0,900.0)))*sun_; ALBEDO = c; AO = open_*0.8; ROUGHNESS = 0.6; tuft.x = 0.01; EMISSION = sky_fill(c,up_.y)*0.8; }
	NORMAL = facing(NORMAL); ALBEDO = whole(ALBEDO); EMISSION = whole(EMISSION);
}

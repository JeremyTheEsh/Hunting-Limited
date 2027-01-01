// One deer made into any other. Every corner of the sculpted skin has its numbers in these textures; the uniforms say whose body to give it,
// what colour, and how he stands. Skin and hair both start here, so the hair always grows where the skin really is.
uniform sampler2D t_pos : repeat_disable, filter_nearest;       // where the corner is in the sculpture, metres
uniform sampler2D t_nd : repeat_disable, filter_nearest;        // which way it faces, and which way its hair lies
uniform sampler2D t_nd2 : repeat_disable, filter_nearest;       // which way it faces on a doe
uniform sampler2D t_col : repeat_disable, filter_nearest;       // colour, and how open it is to the sky
uniform sampler2D t_par : repeat_disable, filter_nearest;       // hair: how long, how far it stands off, how banded; and how bare the skin is
uniform sampler2D t_doe : repeat_disable, filter_nearest;       // what a doe's slim neck and bare brow take off; and what it is: skin, eye, lid or hoof
uniform sampler2D t_bone : repeat_disable, filter_nearest;
uniform sampler2D t_wgt : repeat_disable, filter_nearest;
uniform vec4 bones[117];                                        // three rows for each of 39 bones, his build already in them
uniform vec4 build_a = vec4(0.0);                               // rutting neck taken off, antler bases taken off, a fawn's round brow, muzzle shortened
uniform vec4 build_b = vec4(0.0);                               // eye bigger by, belly, back sagging, breastbone drawn in
uniform vec4 look_a = vec4(1.0,1.0,1.0,0.0);                    // tint of the coat; dark brow
uniform vec4 look_b = vec4(0.0);                                // grey face, stained hocks, torn ear (1 his left, 2 his right), white patches
uniform vec4 patches[46];                                       // where the white is on a piebald, and how wide
uniform float bend = 0.0369037;                                 // how much t_doe counts, metres
uniform float breath = 0.0;
uniform float flare = 0.0;                                      // his tail: 0 hanging, 1 up and spread
const vec3 EYE = vec3(0.0495,1.1365841566694064,0.4150418817885471);
const float S15 = 0.25881904510252074, C15 = 0.9659258262890683;

ivec2 at(int i){ return ivec2(i&255,i>>8); }
vec3 unfold(vec2 e){ e = e*2.0-1.0; vec3 v = vec3(e,1.0-abs(e.x)-abs(e.y)); if(v.z<0.0) v.xy = (1.0-abs(v.yx))*vec2(v.x>=0.0?1.0:-1.0,v.y>=0.0?1.0:-1.0); return normalize(v); }
float sm(float a, float b, float x){ float t = clamp((x-a)/(b-a),0.0,1.0); return t*t*(3.0-2.0*t); }
float sq(float x){ return x*x; }
vec2 face_uv(vec3 p){ return vec2(-(p.y-1.12)*S15+(p.z-0.305)*C15,(p.y-1.12)*C15+(p.z-0.305)*S15); }      // along the face, and up from it

// how much of a corner belongs to the head, and how much to the trunk
vec2 parts(ivec4 b, vec4 w){ vec2 o = vec2(0.0); for(int i=0;i<4;i++){ int k = b[i]; if(k>7&&k<14) o.x += w[i]; else if(k<4||k==17||k==23) o.y += w[i]; } return o; }

// the soft changes of shape, made before the bones move anything. fit.gd does the same sum for the few places it needs
vec3 soft(vec3 p, float head, float trunk){
	if(head>0.0){
		vec2 q = face_uv(p); float t = q.x-0.082;
		if(build_b.x!=0.0){ vec3 d = p-vec3(p.x<0.0?-EYE.x:EYE.x,EYE.yz); p += d*build_b.x*(1.0-sm(0.024,0.056,length(d)))*head; q = face_uv(p); }
		if(build_a.z>0.0) q.y += 0.01*build_a.z*exp(-sq((q.x-0.062)/0.050))*sm(0.030,0.075,q.y)*max(0.0,1.0-sq(p.x/0.066))*head;
		if(build_a.w!=0.0&&t>0.0){ float a = min(1.0,t/0.06), n = sm(0.05,0.17,t)*build_a.w*head; q.x -= build_a.w*(0.06*(a*a*a-a*a*a*a*0.5)+max(0.0,t-0.06))*head; p.x *= 1.0-0.22*n; q.y = -0.010+(q.y+0.010)*(1.0-0.34*n); }
		p.yz = vec2(1.12-q.x*S15+q.y*C15,0.305+q.x*C15+q.y*S15);
	}
	if(trunk>0.0){
		p.y -= 0.01*build_b.y*sq(sin(PI*clamp((p.z+0.62)/0.60,0.0,1.0)))*sm(0.78,0.60,p.y)*trunk; p.y -= 0.01*build_b.z*sq(sin(PI*clamp((p.z+0.54)/0.48,0.0,1.0)))*sm(0.80,0.95,p.y)*trunk; }
	if(head<1.0&&p.z>0.0&&p.y>0.5&&p.y<0.84) p.z -= 0.01*build_b.w*(1.0-head)*exp(-sq((p.y-0.662)/0.050))*sm(0.0,0.13,p.z)*sm(0.135,0.06,abs(p.x));
	return p;
}

// his own colour over the sculpture's: p is the spot in the sculpture, colours are as painted, not yet linear
vec3 paint(vec3 c, vec3 p, float head){
	float hi = max(c.r,max(c.g,c.b)), low = min(c.r,min(c.g,c.b)), white = sm(0.4627,0.7059,hi)*sm(0.34,0.16,hi>0.0?(hi-low)/hi:0.0); c *= mix(look_a.rgb,vec3(1.0),white);
	if(head>0.5){
		vec2 q = face_uv(p); float brow = sm(0.020,0.050,q.x)*sm(0.185,0.13,q.x)*sm(0.030,0.058,q.y+q.x*0.16)*sm(0.050,0.026,abs(p.x))*(1.0-white), k = 1.0-0.52*look_a.w*brow; c *= k*mix(vec3(1.0),vec3(1.0,0.98,0.95),step(0.001,look_a.w));      // the dark forehead of a rutting buck
		c = mix(c,vec3(0.659,0.627,0.588),0.42*look_b.x*sm(0.02,0.10,q.x)*(1.0-brow*0.5)*(1.0-white));      // faces frost over with age
	}
	float h = length(vec3((abs(p.x)-0.058)/0.034,(p.y-0.455)/0.060,(p.z+0.650)/0.055)); if(h<1.6) c = mix(c,vec3(0.6745,0.5725,0.4549)*look_a.g,sm(0.4314,0.2353,hi)*sm(1.6,0.9,h)*(1.0-look_b.y)*0.8);      // only rutting bucks stain their hocks
	return c;
}
// white where white has no business, in the same places on him every year
float blot_(vec3 p){ p = fract(p*vec3(0.1031,0.1130,0.1370)); p += dot(p,p.yzx+33.33); return fract((p.x+p.y)*p.z); }
float smear(vec3 p){ vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); vec2 o = vec2(0.0,1.0);
	return mix(mix(mix(blot_(i),blot_(i+o.yxx),f.x),mix(blot_(i+o.xyx),blot_(i+o.yyx),f.x),f.y),mix(mix(blot_(i+o.xxy),blot_(i+o.yxy),f.x),mix(blot_(i+o.xyy),blot_(i+o.yyy),f.x),f.y),f.z); }
// white on a piebald: each patch is pulled out of round, its edge runs out in ragged fingers, and brown hairs show through near the rim
float pied(vec3 p){
	if(look_b.w<0.5) return 0.0; float m = -9.0; vec3 q = p+(vec3(smear(p*11.0),smear(p*11.0+7.3),smear(p*11.0+19.1))-0.5)*0.110; float rag = (smear(p*34.0)-0.5)*0.050+(smear(p*95.0)-0.5)*0.022;
	for(int i=0;i<46;i++) if(patches[i].w>0.0){ float k = fract(float(i)*0.618+patches[i].w*37.0), r = patches[i].w; vec3 d = (q-patches[i].xyz)*vec3(1.0,mix(0.80,1.45,k),mix(1.35,0.72,k)); m = max(m,r-length(d)); }
	return sm(-0.007,0.009,m+rag); }
const vec3 CREAM = vec3(0.925,0.870,0.776);
// from paint to light. White fur is never paper white, least of all under this game's sun, which also turns brown fur redder than it is
vec3 lit(vec3 c){ c = pow(c,vec3(2.2)); float g = dot(c,vec3(0.4,0.45,0.15)); return mix(vec3(g),c,0.80)*vec3(0.97,1.0,1.03)*mix(1.0,0.56,sm(0.16,0.62,g)); }
// while the tail hangs, the white of it is tucked against his rump, out of the light. Raised, it is the brightest thing in the woods
vec3 tucked(vec3 c, int bone){ return bone>13&&bone<17 ? c*mix(1.0,mix(0.46,1.40,sm(0.08,0.50,flare)),sm(0.06,0.26,dot(c,vec3(0.333)))) : c; }
// the bite missing from a torn ear
bool bitten(vec3 p){ return look_b.z>0.5&&(look_b.z<1.5)==(p.x>0.0)&&length((vec3(abs(p.x),p.yz)-vec3(0.1690,1.2275,0.2910))*vec3(1.0,0.9,0.5))<0.0165; }

// how the bones that hold a corner have moved it, as three rows
void hold(ivec4 b, vec4 w, out vec4 r0, out vec4 r1, out vec4 r2){
	b *= 3; r0 = bones[b.x]*w.x+bones[b.y]*w.y+bones[b.z]*w.z+bones[b.w]*w.w; b += 1; r1 = bones[b.x]*w.x+bones[b.y]*w.y+bones[b.z]*w.z+bones[b.w]*w.w; b += 1; r2 = bones[b.x]*w.x+bones[b.y]*w.y+bones[b.z]*w.z+bones[b.w]*w.w; }
vec3 swell(vec3 p){ return vec3(exp(-sq((p.z+0.21)/0.17)-sq((p.y-0.75)/0.17))*breath); }      // breathing: how far the ribs stand out here

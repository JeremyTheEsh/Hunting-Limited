shader_type spatial;
// One patch of ground, reused all over the property: heights come from a picture. Leaves, pine straw, sand, mud and turf
// are photographed or built up needle by needle. In the _n pictures red and green are the surface direction, blue is roughness
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter2 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter2_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D straw : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D straw_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mud : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D turf : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D turf_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D splat : repeat_disable, filter_linear_mipmap;
uniform sampler2D path : hint_default_black, repeat_disable, filter_linear_mipmap;
uniform sampler2D zone : repeat_disable, filter_linear_mipmap;
uniform sampler2D feel : repeat_disable, filter_linear_mipmap;
uniform sampler2D height : repeat_disable, filter_nearest;
uniform float cell = 2.0;
uniform float wet = 0.0;
uniform float dry = 0.0;            // open ground is copper-coloured broomsedge litter rather than mown field
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform float land_size = 512.0;
uniform vec3 eye_at;
vec2 fold(vec2 u){ u = abs(u); return 1.0-abs(1.0-u); }
// how much sky a spot under the trees can see: the floor of thick woods is far darker than the sky above it
float shelter(vec3 w, float up){ vec2 c = textureLod(canopy, fold(w.xz/land_size+0.5), 0.0).rg; return (1.0-0.55*c.r*smoothstep(19.0,2.0,up))*(1.0-0.45*c.g*smoothstep(3.6,0.2,up)); }
varying vec3 wp; varying float occ;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y); }
float hgt(ivec2 i){ int m = textureSize(height,0).x-1; i = abs(i); i = m-abs(m-i); return texelFetch(height,i,0).r; }
uniform float reach = 26.0; varying float near_;
// ground height between the grid points, the same two triangles the ground itself is drawn with
float flat_(vec2 p){ vec2 q = (p+0.5*land_size)/cell; ivec2 i = ivec2(floor(q)); vec2 f = fract(q); float a = hgt(i), b = hgt(i+ivec2(1,0)), c = hgt(i+ivec2(0,1)), d = hgt(i+ivec2(1,1)); return f.x+f.y < 1.0 ? a+(b-a)*f.x+(c-a)*f.y : d+(c-d)*(1.0-f.x)+(b-d)*(1.0-f.y); }
// how high litter has piled against a trunk of radius r: more on some sides than others, nothing at the outer edge
float heap(vec2 off, float r, float sd){ float an = atan(off.x,off.y), l = length(off); float w = 0.62+0.24*sin(an*2.0+sd*6.28)+0.14*sin(an*5.0-sd*17.0)+0.12*sin(an*9.0+sd*40.0); float R = (r*2.7+0.34)*(0.82+0.22*sin(an*3.0+sd*9.0)*0.7+0.10*sin(an*7.0+sd*31.0)); float u = clamp((l-r*0.9)/max(R-r*0.9,0.01),0.0,1.0); w += 0.16*sin(an*23.0+sd*70.0)+0.10*sin(an*37.0-sd*51.0); return min(0.055+0.42*r,0.170)*w*pow(1.0-u,1.6); }
varying float sunny;
#define LOOSE 1.0
#define GLINT 0.0035
#include "res://shaders/sun.gdshaderinc"
void vertex(){
	vec3 o = (MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz; float r = INSTANCE_CUSTOM.r, sd = INSTANCE_CUSTOM.g; float u = VERTEX.y; vec2 dir = VERTEX.xz; vec2 off = dir*mix(r*0.75,r*3.0+0.44,u);
	float show = smoothstep(reach,reach*0.68,distance(o.xz,eye_at.xz)); vec2 p = o.xz+off; const float e = 0.03;
	float h = flat_(p), m = heap(off,r,sd)*show; vec2 s = vec2(flat_(p+vec2(0.6,0.0))-flat_(p-vec2(0.6,0.0)), flat_(p+vec2(0.0,0.6))-flat_(p-vec2(0.0,0.6)))/1.2 + show*vec2(heap(off+vec2(e,0.0),r,sd)-heap(off-vec2(e,0.0),r,sd), heap(off+vec2(0.0,e),r,sd)-heap(off-vec2(0.0,e),r,sd))/(2.0*e);
	vec3 w = vec3(p.x,h+m-0.004-0.02*smoothstep(0.85,1.0,u)-0.05*(1.0-show),p.y); near_ = mix(1.0,smoothstep(-0.1,0.75,(length(off)-r*1.35)/(r*1.2+0.20)),show);
	VERTEX = (inverse(MODEL_MATRIX)*vec4(w,1.0)).xyz; NORMAL = normalize(vec3(-s.x,1.0,-s.y)); TANGENT = vec3(1.0,0.0,0.0); BINORMAL = vec3(0.0,0.0,1.0); wp = vec3(p.x,h,p.y); UV = p; occ = shelter(wp,0.0);
}
// height-weighted mix: whichever surface stands taller shows through
float hb(float a, float b, float t){ float x=a+(1.0-t), y=b+t; float m=max(x,y)-0.22; return max(y-m,0.0)/(max(x-m,0.0)+max(y-m,0.0)); }
void fragment(){
	vec2 fu = fold(wp.xz/land_size+0.5); vec4 s = texture(splat, fu); vec4 z = texture(zone, fu); float pool = texture(feel, fu).r*2.0;
	const mat2 R = mat2(vec2(0.8,0.6),vec2(-0.6,0.8));
	vec2 a = wp.xz/3.9, b = R*wp.xz/3.3;
	float big = vn(wp.xz*0.06)*0.6+vn(wp.xz*0.21)*0.4; float mid = vn(wp.xz*0.9);
	float m = smoothstep(0.16,0.58,vn(wp.xz*0.42)*0.55+vn(wp.xz*0.11+7.0)*0.45);
	vec4 A = texture(litter,a), B = texture(litter2,b); vec4 An = texture(litter_n,a), Bn = texture(litter2_n,b);
	Bn.xy = (transpose(R)*(Bn.xy*2.0-1.0))*0.5+0.5;
	float k = hb(A.a,B.a,m);
	vec3 L = mix(A.rgb,B.rgb,k); vec4 LN = mix(An,Bn,k); float lh = mix(A.a,B.a,k);
	// seen from far off, one more scale of the same leaves breaks up the repeat
	float farw = smoothstep(12.0,55.0,length(VERTEX)); L *= mix(vec3(1.0), 0.45+1.1*texture(litter,wp.xz/17.0).rgb/vec3(0.42,0.34,0.27), 0.35*farw+0.12);
	L *= mix(0.74,1.10,big); L = mix(vec3(dot(L,vec3(0.35,0.5,0.15))), L, 0.74)*vec3(0.97,1.00,0.90);
	// pine straw drifts over the leaves
	vec2 sa = wp.xz/2.4, sb = R*wp.xz/2.9; vec4 P = texture(straw,sa), Q = texture(straw,sb); vec4 Pn = texture(straw_n,sa), Qn = texture(straw_n,sb); Qn.xy = (transpose(R)*(Qn.xy*2.0-1.0))*0.5+0.5;
	float pq = hb(P.a,Q.a,smoothstep(0.35,0.65,vn(wp.xz*0.33+3.0))); vec3 pc = mix(P.rgb,Q.rgb,pq); pc = mix(vec3(dot(pc,vec3(0.36,0.50,0.14))),pc,0.40)*vec3(1.12,1.10,1.00)*mix(0.80,1.18,big)*mix(0.92,1.08,mid); vec4 pn = mix(Pn,Qn,pq);
	float ps = hb(lh, mix(P.a,Q.a,pq), smoothstep(0.06,0.94, z.r*mix(0.50,1.0,near_)+(vn(wp.xz*0.55+11.0)-0.5)*0.62+(vn(wp.xz*2.3)-0.5)*0.34)); L = mix(L,pc,ps); LN = mix(LN,pn,ps); lh = mix(lh,mix(P.a,Q.a,pq),ps);
	L = mix(L, L*vec3(0.50,0.45,0.42)+vec3(0.010,0.007,0.004), s.g*0.35);
	// deer trails: the leaves are gone down the middle and the dirt under them is packed dark and a little damp, with bits of leaf trodden into it
	float worn = texture(path, fu).r; worn = smoothstep(0.16,0.62, worn + (vn(wp.xz*3.7)-0.5)*0.34 + (vn(wp.xz*11.0)-0.5)*0.22)*smoothstep(0.02,0.14,worn);
	vec4 Tx = texture(mud,wp.xz/1.9); vec4 Tn = texture(mud_n,wp.xz/1.9); const vec3 lum_ = vec3(0.3,0.6,0.1); float grit = clamp(dot(Tx.rgb,lum_)/max(dot(textureLod(mud,wp.xz/1.9,9.0).rgb,lum_),0.001),0.35,1.9);
	vec3 tc = mix(vec3(0.066,0.043,0.029),vec3(0.088,0.064,0.045),z.r)*mix(1.0,grit,0.75)*mix(0.82,1.14,mid); tc = mix(tc, L*0.80, 0.70*smoothstep(0.62,0.80,vn(wp.xz*15.0)*0.7+vn(wp.xz*5.0)*0.3));
	L = mix(L,tc,worn); LN = mix(LN,Tn,worn); lh = mix(lh,0.12,worn*0.7);
	vec4 G = texture(turf,wp.xz/2.4); vec3 G2 = texture(turf,R*wp.xz/7.7).rgb;
	vec3 gc = mix(G.rgb,G2,0.40); gc = mix(vec3(dot(gc,vec3(0.3,0.55,0.15))), gc, 0.78); gc = mix(gc*vec3(0.98,0.96,0.80), gc*vec3(0.74,0.88,0.76), big);
	float gl = dot(gc,vec3(0.3,0.55,0.15)); float sl = dot(pc,vec3(0.5,0.4,0.1)); gc = mix(gc, mix(sl*vec3(2.55,2.00,1.48)+gl*vec3(0.30,0.22,0.14), L*0.85, 0.75*smoothstep(0.42,0.80,vn(wp.xz*0.45+20.0))), dry);
	// the field: greener hollows, paler rises, old mowing rows, thin places
	{ float f1 = vn(wp.xz*0.018+3.0), f2 = vn(wp.xz*0.055+9.0), rows = sin((wp.x*0.94+wp.z*0.34+2.5*vn(wp.xz*0.03))*1.15)*0.5+0.5; gc *= mix(vec3(0.78,0.92,0.74),vec3(1.20,1.08,0.92),f1)*mix(0.84,1.14,f2)*mix(0.93,1.07,rows); gc = mix(gc, vec3(0.30,0.25,0.15)*(0.7+0.6*mid), (1.0-dry)*0.35*smoothstep(0.62,0.85,f2*0.6+f1*0.5)); }
	float edge = hb(lh, G.a, smoothstep(0.18,0.80, s.b + (vn(wp.xz*1.3)-0.5)*0.55));
	vec4 GN = texture(turf_n,wp.xz/2.4); vec4 NN = mix(LN,GN,edge); gc *= mix(vec3(0.80,0.86,0.50),vec3(1.0),dry); vec3 C = mix(L,gc,edge); float hh = mix(lh,G.a,edge);
	C = mix(C, tc*1.15, worn*edge*0.62);      // across the grass it's a beaten line, not bare dirt
	// old roads: two worn wheel tracks of sand with straw between and washed in from the sides
	float sd = smoothstep(0.10,0.86,z.g+(vn(wp.xz*0.8+5.0)-0.5)*0.55+(vn(wp.xz*3.1)-0.5)*0.36); vec4 Sx = texture(sand,wp.xz/2.1); vec4 Sn = texture(sand_n,wp.xz/2.1); float sm = hb(hh,Sx.a*0.8+0.1,sd*0.92);
	C = mix(C, Sx.rgb*vec3(1.12,1.07,1.0)*mix(0.95,1.35,big)*mix(0.85,1.08,mid), sm); NN = mix(NN,Sn,sm); hh = mix(hh,Sx.a,sm);
	float md = smoothstep(0.20,0.75,z.b+(vn(wp.xz*0.7+31.0)-0.5)*0.45); vec4 Mx = texture(mud,wp.xz/2.7); vec4 Mn = texture(mud_n,wp.xz/2.7); float mm = hb(hh,Mx.a,md*0.95); vec3 mc = mix(vec3(dot(Mx.rgb,vec3(0.33))),Mx.rgb,0.55)*vec3(0.78,0.68,0.58);
	C = mix(C,mc,mm); NN = mix(NN,Mn,mm); float damp = max(wet, max(mm*0.75, smoothstep(-0.02,0.05,pool)));
	sunny = sun_through(wp,0.0,-VERTEX.z); ALBEDO = C*mix(1.0,0.50,damp)*mix(1.0,1.65,night); vec2 nxy = NN.xy; NORMAL_MAP = vec3(nxy, 1.0); NORMAL_MAP_DEPTH = mix(mix(0.45,0.95,max(k,ps)),0.8,edge)*mix(1.0,0.55,farw);
	ROUGHNESS = mix(clamp(NN.b*1.08,0.72,1.0),0.58,damp); SPECULAR = mix(0.14,0.22,damp)*mix(0.35,1.0,occ);
	AO = occ*mix(1.0, smoothstep(0.02,0.40,hh), 0.45*(1.0-edge)); AO_LIGHT_AFFECT = 0.30; ALBEDO *= mix(vec3(0.60,0.57,0.55),vec3(1.0),near_); AO *= mix(0.55,1.0,near_);
}

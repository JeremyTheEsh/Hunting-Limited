// The coat of a deer. It starts as a photograph of a real one; the brown in it is then turned to this one animal's own colour,
// with the white, the black and the blotches where no other deer has them.
uniform sampler2D photo : source_color, repeat_disable, filter_linear_mipmap_anisotropic;      // the coat as photographed
uniform sampler2D hair : repeat_disable, filter_linear_mipmap_anisotropic;      // how high each hair stands, how brown, skin and eye, how fine
uniform sampler2D bumps : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
instance uniform vec4 coat_a : instance_index(0) = vec4(0.170,0.118,0.074,1.0);      // the coat itself, and how strongly the hairs show
instance uniform vec4 coat_b : instance_index(1) = vec4(0.260,0.150,0.070,0.0);      // legs and haunch; grey in the face
instance uniform vec4 coat_c : instance_index(2) = vec4(1.0,1.0,0.8,0.0);            // white, black, warmth, stain on the hocks
instance uniform vec4 coat_d : instance_index(3) = vec4(1.0,0.0,0.0,0.0);            // which animal, white patches, rubbed neck, wet
instance uniform float torn : instance_index(4) = 0.0;      // an ear with a piece out of it: 1 his left, 2 his right
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform float land_size = 512.0;
vec2 fold(vec2 u){ u = abs(u); return 1.0-abs(1.0-u); }
// how much sky a spot under the trees can see: the floor of thick woods is far darker than the sky above it
float shelter(vec3 w, float up){ vec2 c = textureLod(canopy, fold(w.xz/land_size+0.5), 0.0).rg; return (1.0-0.55*c.r*smoothstep(19.0,2.0,up))*(1.0-0.45*c.g*smoothstep(3.6,0.2,up)); }
uniform vec3 fill = vec3(0.0); uniform float sun_ = 0.50;      // the game has a fierce sun and everything in it is painted a good deal darker than life
varying float occ; varying vec3 rp; varying float part; varying float fold_ao; varying float ln;
uniform vec3 notch = vec3(0.1729,1.3225,-0.5948);
// the bite missing from a torn ear
bool bitten(){ return torn>0.5 && (part>3.5) && (torn<1.5)==(rp.x<0.0) && length((vec3(abs(rp.x),rp.yz)-notch)*vec3(1.0,0.85,0.5))<0.0135; }
float hs(vec3 p){ p = fract(p*vec3(0.1031,0.1130,0.1370)); p += dot(p,p.yzx+33.33); return fract((p.x+p.y)*p.z); }
float ns(vec3 p){ vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(mix(hs(i),hs(i+vec3(1,0,0)),f.x),mix(hs(i+vec3(0,1,0)),hs(i+vec3(1,1,0)),f.x),f.y),mix(mix(hs(i+vec3(0,0,1)),hs(i+vec3(1,0,1)),f.x),mix(hs(i+vec3(0,1,1)),hs(i+vec3(1,1,1)),f.x),f.y),f.z); }
varying vec3 blotch;      // the slow changes of shade, worked out at each corner of the skin rather than at each pixel: broad, finer, and white patches
vec3 blotches(vec3 rp_){
	float s = coat_d.x; float w = -1.0;
	if(coat_d.y>0.0) for(int i=0;i<5;i++){          // white where white has no business: each deer that has it has it in the same places every year
		if(float(i)*0.21>coat_d.y) break; float q = float(i)*3.7+s*91.0; vec3 at = vec3((hs(vec3(q,1.0,2.0))-0.5)*0.36, mix(0.55,0.98,hs(vec3(q,5.0,3.0))), mix(-0.42,0.58,hs(vec3(q,9.0,4.0)))); float rad = mix(0.025,0.115,hs(vec3(q,7.0,8.0)))*coat_d.y;
		w = max(w, rad-length((rp_-at)*vec3(0.75,1.15,0.85))-(ns(rp_*26.0+q)-0.5)*0.150); }
	return vec3(ns(rp_*vec3(5.0,6.0,4.5)+s*17.3), ns(rp_*vec3(15.0,19.0,13.0)+s*7.1), w);
}
const vec3 MEAN = vec3(0.352,0.216,0.120);      // the brown of the photographed coat, on average
float grey(vec3 c){ return dot(c,vec3(0.4,0.45,0.15)); }
vec3 coat_of(vec3 c, vec4 h){
	float brown = h.g, wet = smoothstep(0.10,0.40,h.b);
	float leg = smoothstep(0.60,0.42,rp.y); vec3 own = mix(coat_a.rgb, coat_b.rgb*0.92, leg*0.8); vec3 tint = own/mix(MEAN,vec3(0.45,0.30,0.18),leg);
	// winter hair: the photograph was of a summer-bright animal, so its reds are calmed before his own colour goes on
	vec3 b = mix(vec3(grey(c))*vec3(1.16,0.98,0.72), c, 0.55)*tint; b *= mix(0.92,1.10,blotch.x)*mix(0.96,1.05,blotch.y);
	b = mix(b, vec3(grey(b))*vec3(1.05,1.0,0.94), 0.30*smoothstep(-0.36,-0.62,rp.z)*smoothstep(0.75,1.0,rp.y));      // face and neck run greyer than the barrel
	b *= mix(1.0,0.55,smoothstep(0.86,0.985,rp.y)*smoothstep(-0.46,-0.30,rp.z));      // darker along the back
	b *= 0.88; vec3 w = c*mix(0.62,0.86,clamp(coat_c.x*0.6,0.0,1.0)); w = mix(w, w*mix(vec3(1.0),vec3(0.80,0.74,0.66),0.5), 0.7);      // white fur is never paper white
	c = mix(w, b, brown)*mix(1.0,0.42,wet);
	float face = smoothstep(-0.68,-0.78,rp.z)*smoothstep(0.98,1.04,rp.y); c = mix(c, vec3(0.30,0.27,0.23)*(0.6+0.8*h.a), coat_b.a*face*0.40*brown);      // old faces go grey
	float neck = smoothstep(-0.30,-0.44,rp.z)*(1.0-face); c = mix(c, vec3(grey(c))*vec3(0.92,0.82,0.72), coat_d.z*neck*0.55*brown);      // and a rutting buck's neck is rubbed dull
	if(coat_d.y>0.0) c = mix(c, vec3(0.62,0.56,0.47)*(0.75+0.4*h.r), smoothstep(-0.040,0.045,blotch.z+(h.a-0.5)*0.050+(h.r-0.5)*0.034)*0.75*(1.0-wet));
	// the stain on the inside of the hocks
	vec2 q = vec2((rp.y-0.385)/0.056,(rp.z-0.560)/0.060); float hock = exp(-dot(q,q))*smoothstep(0.122,0.100,abs(rp.x)); c = mix(c, vec3(0.040,0.021,0.011), clamp(coat_c.w*hock*1.5,0.0,0.95)); float run_ = smoothstep(0.37,0.31,rp.y)*smoothstep(0.12,0.26,rp.y)*smoothstep(0.545,0.59,rp.z); c = mix(c, vec3(0.060,0.034,0.018), run_*0.45*clamp(coat_c.w-0.55,0.0,1.0));
	return c*sun_*mix(1.0,0.45,coat_d.w);
}
// the photograph, its flecks calmed on the neck and the backs of the ears where they stand out like scales
vec3 fleck(vec2 uv){ vec3 c = texture(photo,uv).rgb; float k = 0.50*smoothstep(-0.18,-0.34,rp.z)*smoothstep(0.80,0.90,rp.y)*smoothstep(-0.66,-0.60,rp.z)+(part>3.5?0.35:0.0)+0.18; return mix(c,textureLod(photo,uv,3.2).rgb,k); }

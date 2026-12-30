// The coat of a deer. Every hair was combed into place once, on a flat map of the hide; here it gets its colours, which are
// this one animal's own: base coat, warmth of the legs, how much white and black, blotches where no other deer has them.
uniform sampler2D hair : repeat_disable, filter_linear_mipmap_anisotropic; uniform sampler2D mark : repeat_disable, filter_linear_mipmap_anisotropic;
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
bool bitten(){ return torn>0.5 && (part>3.5) && (torn<1.5)==(rp.x<0.0) && length((vec3(abs(rp.x),rp.yz)-notch)*vec3(1.0,0.75,1.0))<0.021; }
float hs(vec3 p){ p = fract(p*vec3(0.1031,0.1130,0.1370)); p += dot(p,p.yzx+33.33); return fract((p.x+p.y)*p.z); }
float ns(vec3 p){ vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(mix(hs(i),hs(i+vec3(1,0,0)),f.x),mix(hs(i+vec3(0,1,0)),hs(i+vec3(1,1,0)),f.x),f.y),mix(mix(hs(i+vec3(0,0,1)),hs(i+vec3(1,0,1)),f.x),mix(hs(i+vec3(0,1,1)),hs(i+vec3(1,1,1)),f.x),f.y),f.z); }
varying vec3 blotch;      // the slow changes of shade, worked out at each corner of the skin rather than at each pixel: broad, finer, and white patches
vec3 blotches(vec3 rp_){
	float s = coat_d.x; float w = -1.0;
	if(coat_d.y>0.0) for(int i=0;i<5;i++){          // white where white has no business: each deer that has it has it in the same places every year
		if(float(i)*0.21>coat_d.y) break; float q = float(i)*3.7+s*91.0; vec3 at = vec3((hs(vec3(q,1.0,2.0))-0.5)*0.36, mix(0.55,0.98,hs(vec3(q,5.0,3.0))), mix(-0.42,0.58,hs(vec3(q,9.0,4.0)))); float rad = mix(0.025,0.115,hs(vec3(q,7.0,8.0)))*coat_d.y;
		w = max(w, rad-length((rp_-at)*vec3(0.75,1.15,0.85))-(ns(rp_*26.0+q)-0.5)*0.050); }
	return vec3(ns(rp_*vec3(5.0,6.0,4.5)+s*17.3), ns(rp_*vec3(15.0,19.0,13.0)+s*7.1), w);
}
vec3 coat_of(vec3 h, vec4 m){
	 float k = coat_a.a*mix(1.0,0.45,smoothstep(0.0016,0.0065,length(fwidth(rp)))); float s = coat_d.x;
	float big = blotch.x, mid = blotch.y;
	vec3 base = coat_a.rgb*mix(0.78,1.24,big)*mix(0.86,1.14,mid);
	base = mix(base, vec3(dot(base,vec3(0.4,0.45,0.15)))*vec3(1.05,1.0,0.94), 0.30*smoothstep(-0.30,-0.62,rp.z)*smoothstep(0.75,1.0,rp.y));      // face and neck run greyer than the barrel
	// grey at the root, a light band near the tip, a dark tip: that is what makes a deer look salted
	float body = (0.62+0.60*h.r)*(0.95+0.10*h.b); vec3 c = base*mix(1.0,body,k); vec3 band = mix(base,vec3(0.36,0.27,0.17),0.42)*1.30; c = mix(c, band, 0.26*k*smoothstep(0.42,0.80,h.g)*smoothstep(0.25,0.75,h.r)); c = mix(c, base*0.42, 0.30*k*smoothstep(0.34,0.10,h.g)); c *= mix(1.0,0.86,smoothstep(0.55,0.95,h.b)*k*h.r);
	c *= mix(1.0,0.46,smoothstep(0.83,0.965,rp.y)*smoothstep(-0.42,-0.28,rp.z))*mix(1.13,1.0,smoothstep(0.58,0.74,rp.y));      // darker along the back, paler low on the ribs
	c = mix(c, coat_b.rgb*mix(1.0,body,k*0.8)*mix(0.85,1.12,mid), clamp(m.b*coat_c.z*1.1,0.0,0.92));
	c = mix(c, vec3(0.030,0.021,0.015)*(0.5+1.0*h.r), clamp(m.g*coat_c.y,0.0,0.95));
	// old faces go grey, and a rutting buck's neck gets rubbed dull
	float face = smoothstep(-0.62,-0.72,rp.z)*smoothstep(1.02,1.10,rp.y); c = mix(c, vec3(0.30,0.27,0.23)*body, coat_b.a*face*0.55*(1.0-m.a));
	float neck = smoothstep(-0.26,-0.40,rp.z)*(1.0-face); c = mix(c, vec3(dot(c,vec3(0.4,0.45,0.15)))*vec3(0.92,0.82,0.72), coat_d.z*neck*0.55);
	vec3 wc = mix(vec3(0.56,0.49,0.38),vec3(0.80,0.73,0.61),h.r)*(0.86+0.18*h.b); float w = clamp(m.r*mix(0.72,1.10,coat_c.x),0.0,1.0)*step(0.02,coat_c.x);
	if(coat_d.y>0.0) w = max(w, smoothstep(-0.020,0.020,blotch.z+(h.r-0.5)*0.030+(h.b-0.5)*0.024)*0.62);
	c = mix(c, wc, w);
	// the stain on the inside of the hocks
	float hock = exp(-dot(vec2((rp.y-0.392)/0.056,(rp.z-0.520)/0.060),vec2((rp.y-0.392)/0.056,(rp.z-0.520)/0.060)))*smoothstep(0.116,0.094,abs(rp.x)); c = mix(c, vec3(0.040,0.021,0.011), clamp(coat_c.w*hock*1.5,0.0,0.95)); float run_ = smoothstep(0.37,0.31,rp.y)*smoothstep(0.12,0.26,rp.y)*smoothstep(0.49,0.53,rp.z); c = mix(c, vec3(0.060,0.034,0.018), run_*0.45*clamp(coat_c.w-0.55,0.0,1.0));
	 c = mix(c, vec3(0.0135,0.0120,0.0115), m.a);
	c = mix(vec3(dot(c,vec3(0.4,0.45,0.15))),c,0.76)*sun_*mix(1.0,1.0-0.35*w,1.0); return c*mix(1.0,0.45,coat_d.w);
}

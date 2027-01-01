shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Every hair its own ribbon. A hair knows only its number: from that it finds the triangle it grows from, and everything else about it is
// read off the three corners. Half a million of them on a deer at arm's length; body.gd draws fewer as he gets smaller in the picture.
#include "res://deer/light.gdshaderinc"
#include "res://deer/coat.gdshaderinc"
#include "res://deer/fur.gdshaderinc"
uniform sampler2D t_hair : repeat_disable, filter_nearest;      // which triangle each hair grows from
uniform sampler2D t_tri : repeat_disable, filter_nearest;       // the three corners of each triangle
uniform sampler2D t_extra : repeat_disable, filter_nearest;     // whiskers and lashes, set by hand
instance uniform float long_ = 0.0;                             // these are the long hairs of neck, belly and tail
uniform float grown = 1.0;                                      // 0 to 1: hairs draw in as he gets too small to need them
uniform float hair_long = 1.0;                                  // a fawn's coat is a little longer for his size
uniform float wide = 1.0;                                       // and his hairs are no finer than anyone's
uniform vec3 motion = vec3(0.0);                                // which way the loose hair streams
varying vec3 dye; varying vec4 about;                           // its colour; and along it, banding, how finely it is seen, sky

uint mixed(uint k){ k = k*747796405u+2891336453u; k = ((k>>((k>>28u)+4u))^k)*277803737u; return (k>>22u)^k; }
float part_(uint k){ return float(k>>8u)*(1.0/16777216.0); }
float cell_hash(ivec3 c, uint s){ return part_(mixed(uint(c.x)*73856093u^uint(c.y)*19349663u^uint(c.z)*83492791u^s)); }

// where one corner of the skin is now
vec3 stand(ivec2 v, vec3 p){
	vec4 d = texelFetch(t_doe,v,0), w = texelFetch(t_wgt,v,0), q, r, o; ivec4 b = ivec4(texelFetch(t_bone,v,0)*255.0+0.5); vec2 f = parts(b,w);
	p = soft(p+(d.xyz*255.0-127.5)/127.0*bend*mix(build_a.x,build_a.y,f.x),f.x,f.y); hold(b,w,q,r,o); return vec3(dot(q,vec4(p,1.0)),dot(r,vec4(p,1.0)),dot(o,vec4(p,1.0))); }

void vertex(){
	float s = VERTEX.x, edge = VERTEX.y, extra = 0.0, r1, r2, r3, head = 0.0; uint j = uint(INSTANCE_ID)*64u+uint(VERTEX.z+0.5); bool lng = long_>0.5;
	vec3 root, n, t, c, seat, p0, p1, p2; vec4 par, w; ivec4 b; ivec2 v0, v1, v2; float width, len, ao, u, x;
	if(lng&&j<144u){
		ivec2 q = ivec2(0,int(j)); vec4 e0 = texelFetch(t_extra,q,0), e1 = texelFetch(t_extra,q+ivec2(1,0),0), e2 = texelFetch(t_extra,q+ivec2(2,0),0), e3 = texelFetch(t_extra,q+ivec2(3,0),0);
		extra = 1.0; r1 = 0.5; r2 = 0.5; r3 = 0.5; seat = e0.xyz; root = soft(e0.xyz,1.0,0.0); n = normalize(e1.xyz); t = normalize(e2.xyz); len = e0.w*0.95; width = e1.w; b = ivec4(int(e2.w+0.5),0,0,0); w = vec4(1.0,0.0,0.0,0.0); c = sqrt(e3.rgb); par = vec4(0.0,0.157,1.0,0.0); ao = 1.0;
	} else {
		// taken in an order that spreads any number of them evenly over him
		uint k = (j*162013u)&262143u; if(!lng) k += 262144u; ivec4 h = ivec4(texelFetch(t_hair,ivec2(int(k&1023u),int(k>>10u)),0)*255.0+0.5); int tri = h.x+h.y*256+h.z*65536;
		ivec4 q0 = ivec4(texelFetch(t_tri,ivec2((tri*2)&511,(tri*2)>>9),0)*255.0+0.5), q1 = ivec4(texelFetch(t_tri,ivec2((tri*2+1)&511,(tri*2+1)>>9),0)*255.0+0.5); v0 = at(q0.x+q0.y*256); v1 = at(q0.z+q0.w*256); v2 = at(q1.x+q1.y*256);
		uint m = mixed(k); r1 = part_(m); m = mixed(m); r2 = part_(m); m = mixed(m); r3 = part_(m); m = mixed(m); u = fract(part_(k*3242174889u)+r2*0.35); x = fract(part_(k*2447445413u)+r3*0.35); if(u+x>1.0){ u = 1.0-u; x = 1.0-x; }
		p0 = texelFetch(t_pos,v0,0).xyz; p1 = texelFetch(t_pos,v1,0).xyz; p2 = texelFetch(t_pos,v2,0).xyz; seat = p0*(1.0-u-x)+p1*u+p2*x; float z = part_(m); ivec2 v = z<u ? v1 : z<u+x ? v2 : v0;
		vec4 nd = texelFetch(t_nd,v,0), col = texelFetch(t_col,v,0), d = texelFetch(t_doe,v,0); par = texelFetch(t_par,v,0); b = ivec4(texelFetch(t_bone,v,0)*255.0+0.5); w = texelFetch(t_wgt,v,0); vec2 of_ = parts(b,w); head = of_.x; float kk = mix(build_a.x,build_a.y,head);
		root = soft(seat+(d.xyz*255.0-127.5)/127.0*bend*kk,of_.x,of_.y); n = normalize(mix(unfold(nd.xy),unfold(texelFetch(t_nd2,v,0).xy),kk)); t = unfold(nd.zw); ao = col.a; root += n*swell(seat);
		// locks: neighbouring hairs share a lean and a tone
		float cm = par.x*12.0*hair_long; vec3 at_ = seat*(lng?76.0:150.0)+(vec3(r1,r2,r3)-0.5)*0.5; ivec3 cc = ivec3(floor(at_)); t += (vec3(cell_hash(cc,1u),cell_hash(cc,2u),cell_hash(cc,3u))-0.5)*(lng?0.30:0.20); t = normalize(t-n*dot(t,n));
		float white = pied(seat); c = mix(paint(col.rgb,seat,head)*(1.0+(cell_hash(cc,4u)-0.5)*0.20),CREAM*(0.94+0.12*r1),white); par.z *= 1.0-white;
		len = max(0.0014,par.x*0.12*hair_long*(0.35+0.65*(1.0-par.w)))*mix(0.70,1.20,r1); width = (0.028+0.022*sqrt(max(0.2,cm)))*0.01; if(bitten(seat)) len = 0.0;
	}
	vec4 q, r, o; hold(b,w,q,r,o); vec3 base = vec3(dot(q,vec4(root,1.0)),dot(r,vec4(root,1.0)),dot(o,vec4(root,1.0))), N = normalize(vec3(dot(cross(r.xyz,o.xyz),n),dot(cross(o.xyz,q.xyz),n),dot(cross(q.xyz,r.xyz),n)));
	vec3 eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz, V = eye-base; float far_ = length(V); V /= far_;
	float px = far_*2.0/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);                        // how much of him one dot of the picture covers here
	if(dot(N,V)<-0.42||len*grown<0.0004)VERTEX = vec3(0.0,0.7,0.0);      // on his far side: shrunk to nothing
	else {
		// the hair leaves the skin at an angle, then lies down along the coat
		float tail = (b.x>13&&b.x<17) ? flare : 0.0; ao = mix(ao,1.0,0.9*sm(0.0,0.45,tail)); float along = clamp((-0.70-seat.z)/0.17,0.0,1.0); vec3 bb = cross(n,t);
		len *= grown*(1.0+tail*mix(1.25,0.05,ss(0.0,0.75,along))); float lift = mix(par.y,mix(0.30,0.12,along)+abs(n.x)*mix(1.25,0.10,pow(along,0.7)),tail);      // a raised flag: broad low down, drawn to a point
		// it follows the skin as it lies now, folds and all: the way it grows is measured against two sides of its triangle, and those are looked up again
		vec3 lie = vec3(dot(q.xyz,t),dot(r.xyz,t),dot(o.xyz,t)); float size = length(lie);
		if(extra<0.5){ vec3 a = stand(v0,p0), e1 = stand(v1,p1)-a, e2 = stand(v2,p2)-a, f1 = p1-p0, f2 = p2-p0, nn = cross(f1,f2); base = a+e1*u+e2*x+N*length(swell(seat)); lie = e1*dot(cross(t,f2),nn)+e2*dot(cross(f1,t),nn); }
		lie = normalize(lie); vec3 dir = normalize(lie+normalize(cross(N,lie))*(r2-0.5)*mix(mix(0.46,0.0,extra),mix(0.34,mix(3.2,0.30,pow(along,0.7)),abs(bb.x)),tail)); float up = lift*mix(1.05,0.50,s)+0.10*(r3-0.35)*(1.0-extra);
		vec3 T = normalize(dir*(1.0-0.3*lift*s)+N*(up-lift*0.55*s)), p = base+(dir*(len*s*(1.0-0.15*lift*s))+N*(len*s*up))*size; float loose = ss(0.02,0.09,len)*(1.0-extra)*(1.0-0.90*tail);                       // tail and brisket hair moves and hangs
		p += (vec3(sin(TIME*1.7+base.x*9.0+r1*2.0),0.0,cos(TIME*1.3+base.z*8.0+r3*2.0))*0.08-motion*0.16-vec3(0.0,1.3,0.0)*loose)*loose*s*s*len;
		// never thinner than a dot; far off the strands blend towards the average coat instead of sparkling
		float wd = width*mix(wide,1.0,extra)*(1.0-pow(s,mix(2.6,1.5,extra))), fine = clamp(wd/px*1.15,0.0,1.0), least = px*mix(0.80,0.95*clamp(wd/px*2.0,0.25,1.0),extra)*step(s,0.98);
		if(extra>0.5&&wd<px*0.30&&s<0.9) least = 0.0;
		p += normalize(cross(T,eye-p))*edge*0.5*max(wd,least); VERTEX = p; NORMAL = N; strand = (MODELVIEW_MATRIX*vec4(T,0.0)).xyz; vec3 seen = (MODEL_MATRIX*vec4(p,1.0)).xyz; occ = shelter(seen,p.y); sunny = sun_through(seen,p.y,-(VIEW_MATRIX*vec4(seen,1.0)).z);
		dye = tucked(lit(c),b.x)*mix(mix(1.0,mix(0.76,1.26,r1),mix(0.30,1.0,fine)),1.0,extra); about = vec4(s,extra>0.5?2.0:par.z*ss(0.12,0.42,r3)*mix(0.30,1.0,fine),fine,ao);
	}
}
void fragment(){
	vec4 by = clamp(about,vec4(0.0),vec4(1.0,2.0,1.0,1.0)); float s = by.x, k = by.y; vec3 c = clamp(dye,0.0,1.3);      // light.gdshaderinc says why
	if(k<1.5){                                              // banded guard hair: grey root, dark shaft, buff ring, black tip
		float ring = ss(0.62,0.70,s)*ss(0.92,0.84,s), tip = ss(0.84,0.97,s); c *= 1.0-ss(0.45,0.05,s)*0.18; c = mix(c,c*vec3(1.75,1.66,1.50)+0.012,ring*k*0.80); c = mix(c,c*0.34,tip*k*0.85); c = mix(c,c*0.86,k*0.5*ss(0.2,0.5,s)*(1.0-ring)); }
	else s = 0.8;
	vec3 N = normalize(facing(NORMAL)); if(!FRONT_FACING) N = -N; NORMAL = N; c = whole(c*sun_); ALBEDO = c; ROUGHNESS = 0.9; SPECULAR = 0.1; tuft = vec4(s,by.z,1.0,1.0); float lit = mix(0.55,1.0,mix(0.68,s,by.z)); vec3 up_ = (INV_VIEW_MATRIX*vec4(N,0.0)).xyz;
	AO = clamp(occ,0.0,1.0)*under(up_.y)*by.w*lit; AO_LIGHT_AFFECT = 0.25; EMISSION = sky_fill(c,up_.y)*by.w*lit; }

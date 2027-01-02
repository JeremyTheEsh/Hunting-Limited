shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// Leaves and grass that always surround you. Each one has a fixed place on the farm; as you walk, the ones left
// behind are reused ahead, so the whole farm is covered for the price of one small patch.
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D height : repeat_disable, filter_nearest;
uniform sampler2D splat : repeat_disable, filter_linear;
uniform sampler2D under : repeat_disable, filter_linear;
uniform sampler2D path : hint_default_black, repeat_disable, filter_linear;      // the deer trails: nothing lies or grows down the middle of one
uniform vec3 eye;
uniform float box = 26.0;
uniform float reach = 12.0;
uniform int kind = 0;              // 0 fallen leaves, 1 woodland grass, 2 field grass
uniform float wet = 0.0;
global uniform vec4 wind_vec;
// The wind. wind_vec: x,z push of the air in m/s, y,w how far the gusts have travelled, so they roll over the land downwind.
// A plant swings at its own pace whatever the wind does: more wind bends it further, not faster.
float blow(vec2 p){ vec2 q = p-wind_vec.yw; float g = 0.5+0.28*sin(q.x*0.16+1.4*sin(q.y*0.11+1.7))+0.22*sin(q.y*0.23+1.1*sin(q.x*0.19)); float s = length(wind_vec.xz)*(0.50+1.0*g); return s*s/(s*s+9.0); }
vec2 downwind(){ return wind_vec.xz/max(length(wind_vec.xz),0.05); }
vec2 swing(float ph, float pace){ float t = TIME*pace; return vec2(sin(t+ph)*(0.65+0.35*sin(TIME*0.41+ph*1.7)), 0.45*sin(t*0.83+ph*2.3)); }
// the whole tree gives a little up high; trunk, limbs and leaves share this
vec2 trunk_bend(vec3 o, float up){ float h = max(up-7.0,0.0)/14.0; vec2 d = downwind(); vec2 b = swing(o.x*0.9+o.z*1.3,0.95); return blow(o.xz)*h*h*(d*(0.16+0.17*b.x)+vec2(-d.y,d.x)*0.12*b.y); }
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform float land_size = 512.0;
uniform vec3 eye_at;
vec2 fold(vec2 u){ u = abs(u); return 1.0-abs(1.0-u); }
// how much sky a spot under the trees can see: the floor of thick woods is far darker than the sky above it
float shelter(vec3 w, float up){ vec2 c = textureLod(canopy, fold(w.xz/land_size+0.5), 0.0).rg; return (1.0-0.55*c.r*smoothstep(19.0,2.0,up))*(1.0-0.45*c.g*smoothstep(3.6,0.2,up)); }
uniform sampler2D zone : repeat_disable, filter_linear;
uniform sampler2D feel : repeat_disable, filter_linear;
uniform float cell = 2.0;
uniform vec3 bare[10];               // scrapes: a deer has pawed the leaves away
uniform float dry = 0.0;
varying float occ;
varying vec3 col; varying float thru;
vec4 h4(vec2 p){ vec4 q = fract(vec4(p.xyxy)*vec4(0.1031,0.1030,0.0973,0.1099)); q += dot(q,q.wzxy+33.33); return fract((q.xxyz+q.yzzw)*q.zywx); }
float ground(vec2 p){
	vec2 g = clamp((p+0.5*land_size)/cell, vec2(0.0), vec2(float(textureSize(height,0).x)-1.001)); ivec2 i = ivec2(g); vec2 f = fract(g);
	float a = texelFetch(height,i,0).r, b = texelFetch(height,i+ivec2(1,0),0).r, c = texelFetch(height,i+ivec2(0,1),0).r, d = texelFetch(height,i+ivec2(1,1),0).r;
	return f.x+f.y < 1.0 ? a+(b-a)*f.x+(c-a)*f.y : d+(c-d)*(1.0-f.x)+(b-d)*(1.0-f.y);
}
varying float sunny;
#define LOOSE 0.52
#define GLINT 0.004
#include "res://shaders/sun.gdshaderinc"
void vertex(){
	vec2 b = MODEL_MATRIX[3].xz; vec2 w = b + box*floor((eye.xz-b)/box+0.5); vec4 r = h4(floor(w*50.0));
	w += (r.zw-0.5)*0.35; vec2 uv = w/land_size+0.5; vec4 zn = textureLod(zone,uv,0.0); float pool = textureLod(feel,uv,0.0).r; vec4 s = textureLod(splat,uv,0.0); float ug = textureLod(under,uv,0.0).r; float open = s.b;
	float d = distance(w,eye.xz); float size = MODEL_MATRIX[1][1]; vec3 v = VERTEX; float p = 1.0; thru = 0.0; float tall = 1.0;
	if(kind==0){ p = (1.0-smoothstep(0.15,0.6,open)-0.30*s.g)*(1.0-0.86*zn.r)*(1.0-0.9*zn.g)*(1.0-0.75*zn.b); }
	else if(kind==1){ p = smoothstep(0.02,0.62,ug)*(1.0-smoothstep(0.35,0.7,open)); tall = 0.65+0.75*ug; }
	else { p = smoothstep(0.35,0.75,open); tall = mix(1.5,0.85,smoothstep(0.5,1.0,open)); }
	float worn = smoothstep(0.18,0.55,textureLod(path,uv,0.0).r); p *= 1.0-(kind==2?0.80:0.93)*worn;
	p *= 1.0-smoothstep(0.02,0.06,pool); if(kind>0) p *= (1.0-zn.g)*(1.0-0.6*zn.b);
	for(int i=0;i<10;i++) if(bare[i].z>0.0) p *= smoothstep(bare[i].z*0.75,bare[i].z*1.15,distance(w,bare[i].xy));
	float keep = step(r.x,p)*(1.0-smoothstep(reach*0.72,reach,d)*step(0.0,1.0));
	size *= mix(0.6,1.25,r.y)*keep;
	float an = r.z*6.2831; mat2 q = mat2(vec2(cos(an),sin(an)),vec2(-sin(an),cos(an)));
	vec3 n = NORMAL; vec2 u = UV;
	if(kind==0){
		// each leaf curls its own way
		float c1 = (r.w-0.25)*1.1, c2 = (fract(r.x*17.0)-0.5)*0.9; v.y += (c1*(v.x*v.x)*4.0 + c2*v.z*v.z*6.0 + (fract(r.y*13.0)-0.5)*0.55*v.x)*1.0; n = normalize(vec3(-c1*v.x*4.0-(fract(r.y*13.0)-0.5)*0.55, 1.0, -c2*v.z*6.0));
		float id = floor(fract(r.x*31.7)*16.0); u = (UV+vec2(mod(id,4.0),floor(id/4.0)))/4.0; UV = u; v.y += 0.03+0.035*r.w; float gb = blow(w)*step(0.80,fract(r.z*23.0)); v.y += 0.16*gb*gb*(1.0+sin(TIME*(5.0+3.0*r.x)+r.y*6.28))*(0.35+v.x*sign(r.x-0.5));      // a few loose ones lift in a gust
		 size *= 0.145;
		col = vec3(mix(0.62,1.12,fract(r.y*7.7)))*mix(vec3(1.0),vec3(0.92,0.93,0.98),r.w);
	} else {
		v.y *= tall; float bend = COLOR.r; float gb = blow(w)*mix(0.55,1.0,shelter(vec3(w.x,0.0,w.y),0.3)); vec2 dw = downwind(), sw = swing(w.x*0.7+w.y*0.55+r.x*1.6,2.5+0.7*r.y);
		vec2 wd = (dw*(0.17+0.10*sw.x)+vec2(-dw.y,dw.x)*0.07*sw.y+dw*0.018*sin(TIME*5.9+r.x*6.28))*gb*bend*(0.4+v.y*2.0); v.y *= 1.0-0.22*gb*bend;
		vec3 tan_ = mix(vec3(0.56,0.45,0.285),vec3(0.40,0.31,0.19),r.w), grn = mix(vec3(0.27,0.30,0.115),vec3(0.38,0.37,0.16),r.w);
		grn = mix(grn,tan_,dry*0.85); if(kind==2){ tan_ = mix(tan_,vec3(0.62,0.49,0.35),dry); v.y *= 1.0+dry*0.9*smoothstep(0.3,0.9,r.w); }
		float g = kind==1 ? step(0.80,fract(COLOR.b*5.0+r.y)) : step(0.28,fract(COLOR.b*5.0+r.y*0.6)); col = pow(mix(tan_,grn,g),vec3(1.9))*2.1*mix(0.70,1.2,COLOR.b)*mix(0.34,1.12,smoothstep(0.0,0.75,COLOR.r)); thru = kind==1 ? 0.30 : 0.18; if(kind==2) col *= 0.62;
		v.xz += (transpose(q)*wd)/max(size,0.01);
	}
	v.xz = q*v.xz; n.xz = q*n.xz; float h = ground(w); vec2 sl = vec2(ground(w+vec2(0.8,0.0))-h, ground(w+vec2(0.0,0.8))-h)/0.8;
	vec3 wp = vec3(w.x,h,w.y)+v*size; wp.y += dot(sl,v.xz*size); n = normalize(n+vec3(-sl.x,0.0,-sl.y)*0.8);
	occ = shelter(wp,0.0); VERTEX = (VIEW_MATRIX*vec4(wp,1.0)).xyz; sunny = sun_through(wp,0.0,-VERTEX.z); NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	if(size<0.001) VERTEX = vec3(0.0,0.0,1.0);
}
void fragment(){
	// along the edge of a thin blade whatever is handed over overshoots (see deer/light.gdshaderinc), and one dot of it shone out for a single frame
	vec4 c = texture(tex,UV); vec3 hue = clamp(col,0.0,1.25);
	if(kind==0){ if(c.a<0.42) discard; ALBEDO = c.rgb*mix(vec3(dot(hue,vec3(0.33))),hue,0.9)*mix(vec3(1.0),vec3(0.96,1.02,0.93),0.9)*mix(1.0,0.5,wet); ROUGHNESS = mix(0.72,0.4,wet); SPECULAR = 0.28; BACKLIGHT = c.rgb*0.10; }
	else { ALBEDO = hue*(c.rgb*1.9)*mix(1.0,0.6,wet); ROUGHNESS = 0.92; SPECULAR = 0.06; BACKLIGHT = hue*clamp(thru,0.0,1.0); }
	AO = clamp(occ,0.0,1.0)*mix(1.0,kind==0?0.58:0.75,night); AO_LIGHT_AFFECT = 0.25*(1.0-night); if(!FRONT_FACING) NORMAL = -NORMAL;
}

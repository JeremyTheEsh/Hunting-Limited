shader_type spatial;
render_mode cull_back;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float scale = 1.0;
uniform float moss = 0.5;
uniform float wet = 0.0;
uniform float slim = 0.0;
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
uniform vec2 span = vec2(0.0,100000.0); varying float occ;
uniform float spread = 1.0;
varying vec3 wn; varying float hgt; varying float id;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
varying float sunny;
#define LOOSE 1.0
#define GLINT 0.008
#include "res://shaders/sun.gdshaderinc"
void vertex(){
	vec3 o = (MODEL_MATRIX*vec4(0,0,0,1)).xyz; float k = COLOR.r*COLOR.r;
	float up = VERTEX.y*length(MODEL_MATRIX[1].xyz); vec2 dw = downwind(), sw = swing(o.x*0.9+o.z*1.3+VERTEX.y*0.35+atan(VERTEX.x,VERTEX.z+0.0001)*step(0.05,k),1.55);
	vec2 bw = trunk_bend(o,up)+blow(o.xz)*k*min(up,14.0)*(dw*(0.008+0.010*sw.x)+vec2(-dw.y,dw.x)*0.008*sw.y); vec3 w = vec3(bw.x,0.0,bw.y);
	if(VERTEX.y<0.75&&COLOR.r<0.12&&abs(NORMAL.y)<0.7){ float rr = length(VERTEX.xz); if(rr<0.75){ float fl = smoothstep(0.75,0.0,VERTEX.y); fl *= fl; float an = atan(VERTEX.x,VERTEX.z), id0 = hash(floor(o.xz*7.0))*6.28; float lobe = 0.5+0.28*sin(an*3.0+id0)+0.22*sin(an*5.0-id0*1.7); VERTEX.xz *= 1.0+fl*(0.18+1.05*lobe*lobe); } }
	hgt = VERTEX.y; float far_ = distance(o.xz,eye_at.xz)+(fract(sin(dot(floor(o.xz*5.0),vec2(127.1,311.7)))*43758.5453)-0.5)*7.0;  occ = shelter(o,VERTEX.y*length(MODEL_MATRIX[1].xyz)); { vec3 w0 = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; sunny = sun_through(w0,up,-(VIEW_MATRIX*vec4(w0,1.0)).z); } id = hash(floor(o.xz*7.0)); wn = mat3(MODEL_MATRIX)*NORMAL;
	VERTEX += (inverse(mat3(MODEL_MATRIX))*w) - NORMAL*slim*max(0.0,1.0-COLOR.r/0.3) + NORMAL*0.20*smoothstep(0.10,0.55,COLOR.r)*distance(o,eye_at)/(0.87*VIEWPORT_SIZE.y)/length(MODEL_MATRIX[1].xyz);      // far branches never thinner than about a pixel
	 if((span.x>0.0&&far_<span.x)||far_>=span.y) VERTEX = vec3(0.0);
}
void fragment(){
	vec2 uv = UV*scale + vec2(id*3.7, id*5.3);
	vec3 c = texture(tex,uv).rgb; vec4 n = texture(tex_n,uv);
	c *= tint*mix(0.80,1.18,id)*mix(vec3(1.0),vec3(1.05,1.0,0.93),fract(id*7.3));
	// damp and moss creep up the north side at the foot of the trunk
	vec3 wnn = normalize(wn); float ms = moss*smoothstep(1.5+id,0.0,hgt)*smoothstep(-0.2,0.9,-wnn.z+0.25*c.g*4.0-0.2)*smoothstep(0.25,0.75,fract(id*3.1)+0.15);
	c = mix(c, vec3(0.075,0.095,0.030)*(0.55+2.2*c.g), clamp(ms,0.0,0.75));
	c *= mix(0.62,1.0,smoothstep(-0.05,0.35,hgt)); { float up_ = hgt-0.26*c.g-0.10*fract(id*9.1)-0.22*texture(tex,UV*scale*0.21+id).g; c = mix(c, vec3(0.19,0.14,0.085)*(0.45+1.6*c.g), smoothstep(0.20,-0.12,up_)*0.80); c *= mix(0.60,1.0,smoothstep(-0.02,0.12,hgt)); }
	ALBEDO = c*mix(1.0,0.55,wet); NORMAL_MAP = vec3(n.xy,1.0); c *= mix(0.55,1.12,smoothstep(0.12,0.60,dot(c,vec3(0.9)))); ALBEDO = c*mix(1.0,0.55,wet); NORMAL_MAP_DEPTH = 1.9; ROUGHNESS = mix(clamp(n.b,0.7,1.0),0.55,wet); SPECULAR = 0.22;
	AO = mix(0.6,1.0,smoothstep(-0.05,0.5,hgt))*occ; AO_LIGHT_AFFECT = 0.3;
}

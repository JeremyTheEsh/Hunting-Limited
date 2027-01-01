shader_type spatial;
render_mode cull_disabled;
// scanned plants, logs and rocks
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cut = 0.0;
uniform float flutter = 0.0;
uniform float through = 0.0;
uniform float wet = 0.0;
uniform float dust = 0.0;          // leaves and dirt gathered on top and around the foot
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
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
varying vec3 wp; varying vec3 wn; varying float id; varying float hgt;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
varying float sunny;
#define LOOSE 1.0
#define GLINT 0.010
#include "res://shaders/sun.gdshaderinc"
void vertex(){
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; vec3 o = MODEL_MATRIX[3].xyz; id = hash(floor(o.xz*7.0)); hgt = VERTEX.y;
	if(flutter>0.0){ float k = COLOR.r*flutter, b = blow(o.xz)*mix(0.55,1.0,shelter(p,hgt)), ph = o.x*1.7+o.z*2.3; vec2 dw = downwind(), sw = swing(ph+dot(p,vec3(0.7,0.5,0.6)),2.3);
		vec2 bw = dw*(0.17+0.11*sw.x)+vec2(-dw.y,dw.x)*0.07*sw.y; float shiver = 0.009*sqrt(b)*(0.55+0.45*sin(TIME*1.3+p.x*1.9+p.z*1.3));
		vec3 w = vec3(bw.x,-0.22*b,bw.y)*b*k + vec3(sin(TIME*6.1+p.y*7.0+ph),0.8*sin(TIME*7.3+p.x*8.0),sin(TIME*5.3+p.z*7.0))*shiver*k; VERTEX += inverse(mat3(MODEL_MATRIX))*w; }
	wp = p; wn = mat3(MODEL_MATRIX)*NORMAL; occ = shelter(p,hgt*length(MODEL_MATRIX[1].xyz)); sunny = sun_through(p,hgt*length(MODEL_MATRIX[1].xyz),-(VIEW_MATRIX*vec4(p,1.0)).z); float far_ = distance(o.xz,eye_at.xz)+(fract(sin(dot(floor(o.xz*5.0),vec2(127.1,311.7)))*43758.5453)-0.5)*7.0;  if((span.x>0.0&&far_<span.x)||far_>=span.y) VERTEX = vec3(0.0);
}
void fragment(){
	vec4 c = texture(tex,UV); vec4 n = texture(tex_n,UV);
	if(cut>0.0){ float a = c.a*(1.0+clamp(log2(max(length(dFdx(UV)),length(dFdy(UV)))*float(textureSize(tex,0).x)),0.0,5.0)*0.25); if(a<cut) discard; }
	vec3 col = c.rgb*tint*mix(0.78,1.2,id); float up = normalize(wn).y;
	if(dust>0.0){ float d = dust*max(smoothstep(0.75,0.98,up+c.g*0.3-0.1)*0.65, smoothstep(0.16,0.0,hgt)); vec4 l = texture(litter,wp.xz/2.6); col = mix(col, l.rgb*0.85, smoothstep(0.35,0.6,d*(0.4+l.a))); }
	ALBEDO = col*mix(1.0,0.55,wet); NORMAL_MAP = vec3(n.xy,1.0); NORMAL_MAP_DEPTH = 1.1; ROUGHNESS = mix(clamp(n.b,0.55,1.0),0.5,wet); SPECULAR = 0.25;
	AO = occ*mix(0.72,1.0,smoothstep(0.0,0.22,hgt)); AO_LIGHT_AFFECT = 0.25; BACKLIGHT = col*through; if(!FRONT_FACING) NORMAL = -NORMAL;
}

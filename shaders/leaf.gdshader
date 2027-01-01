shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float flutter = 1.0;
uniform float rooted = 0.0;         // grows from the ground: the foot stays put and it bends more the higher up, all it's going to by this height
uniform float cut = 0.38;
uniform vec3 tint : source_color = vec3(1.0);
uniform float through = 0.55;      // how much sun shows through a leaf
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
uniform sampler2D tex_n : repeat_disable, filter_linear_mipmap_anisotropic, hint_normal;
uniform bool bumpy = false;
uniform float twig = 0.0;           // bare twigs: never dropped edge-on, lit as one soft mass
uniform float puff = 0.0;           // evergreens: lit as a round bush rather than card by card
uniform float ragged = 0.0;        // needles seen from a way off: open, broken edges rather than solid clumps
uniform float shine = 0.0;
uniform float fill = 0.28;          // how much thin things are thickened with distance
uniform vec2 span = vec2(0.0,100000.0);   // drawn between these distances, melting into the next model
varying vec3 outw; varying float deep; varying float melt; varying float occ;
varying float shade; varying float dist; varying vec3 wpos;
varying float sunny;
#define LOOSE 1.0
#define GLINT (0.006*(1.0-twig))
#include "res://shaders/sun.gdshaderinc"
void vertex(){
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; vec3 oo = MODEL_MATRIX[3].xyz; float up = VERTEX.y*length(MODEL_MATRIX[1].xyz);
	float k = COLOR.r*flutter*(rooted>0.0 ? pow(clamp(VERTEX.y/rooted,0.0,1.0),1.3) : 1.0), b = blow(p.xz)*mix(1.0,mix(0.55,1.0,shelter(p,up)),smoothstep(9.0,2.0,up)), ph = oo.x*1.7+oo.z*2.3; vec2 dw = downwind(), sw = swing(ph+dot(p,vec3(0.55,0.35,0.45)),mix(2.4,1.7,smoothstep(1.0,8.0,up)));
	vec2 bw = dw*(0.21+0.13*sw.x)+vec2(-dw.y,dw.x)*0.09*sw.y; float shiver = 0.018*sqrt(b)*(0.55+0.45*sin(TIME*1.2+p.x*1.3+p.z*0.9)); vec2 tb = flutter > 0.0 ? trunk_bend(oo,up) : vec2(0.0);
	vec3 w = vec3(bw.x,-0.20*b,bw.y)*b*k + vec3(sin(TIME*5.7+p.y*4.0+ph),0.8*sin(TIME*6.9+p.x*5.0),sin(TIME*5.1+p.z*4.0))*shiver*k + vec3(tb.x,0.0,tb.y);
	outw = normalize(mat3(MODEL_MATRIX)*vec3(VERTEX.x,0.35*length(VERTEX.xz)+0.12,VERTEX.z)); deep = smoothstep(0.15,0.85,COLOR.g); VERTEX += inverse(mat3(MODEL_MATRIX))*w; shade = COLOR.g; vec3 o = MODEL_MATRIX[3].xyz; float far_ = distance(o.xz,eye_at.xz)+(fract(sin(dot(floor(o.xz*5.0),vec2(127.1,311.7)))*43758.5453)-0.5)*7.0; melt = ((span.x>0.0&&far_<span.x)||far_>=span.y) ? 0.0 : 1.0; wpos = p; occ = shelter(p,VERTEX.y*length(MODEL_MATRIX[1].xyz)); sunny = sun_through(p,up,-(VIEW_MATRIX*vec4(p,1.0)).z); if(melt<=0.0) VERTEX = vec3(0.0); dist = length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz);
}
void fragment(){
	vec3 gn = normalize(cross(dFdx(VERTEX),dFdy(VERTEX))); if(abs(dot(gn,normalize(VERTEX)))<mix(0.13,0.05,twig)) discard;      // a flat card seen edge-on gives itself away
	vec4 c = texture(tex,UV); ALBEDO = c.rgb*tint*shade;
	// keep thin things from vanishing with distance: coverage is lost in the smaller copies of the picture
	float a = c.a*(1.0+clamp(log2(max(length(dFdx(UV)),length(dFdy(UV)))*float(textureSize(tex,0).x)),0.0,5.0)*fill);
	// close by, needles are drawn one by one. Farther off a spray is mostly gaps, so it is thinned by exactly as much as you could see through it
	if(ragged>0.0){ float k = smoothstep(7.0,22.0,dist)*ragged; vec3 q = floor(wpos*(52.0/max(1.0,floor(dist/11.0)))); float h = fract(sin(dot(q,vec3(12.9898,78.233,37.719)))*43758.5453); a = mix(a, smoothstep(h-0.12,h+0.12,c.a*1.15)*0.92, k); }
	{ float hh = fract(sin(dot(floor(FRAGCOORD.xy),vec2(12.9898,78.233)))*43758.5453); if(smoothstep(0.22,0.55,dist) < hh) discard; }      // a branch you are pushing through goes soft instead of filling your eye
	ALPHA = clamp(a,0.0,1.0); ALPHA_SCISSOR_THRESHOLD = cut; ALPHA_ANTIALIASING_EDGE = cut+0.25; ALPHA_TEXTURE_COORDINATE = UV*vec2(textureSize(tex,0));
	ROUGHNESS = 0.82-0.40*shine; SPECULAR = 0.12+0.5*shine; BACKLIGHT = c.rgb*c.rgb*tint*through*2.0;
	if(bumpy){ vec3 q = texture(tex_n,UV).rgb*2.0-1.0; NORMAL = normalize(NORMAL + 0.55*(q.x*normalize(dFdx(VERTEX))+q.y*vec3(0.0,1.0,0.0))); }
	else if(!FRONT_FACING) NORMAL = -NORMAL;
	if(twig>0.5) NORMAL = normalize(mix(normalize(mat3(VIEW_MATRIX)*vec3(outw.x*0.5,0.9,outw.z*0.5)),NORMAL,0.18));
	if(puff>0.0){ NORMAL = normalize(mix(NORMAL,normalize(mat3(VIEW_MATRIX)*outw),puff)); float ink = mix(0.42,1.0,deep); ALBEDO = mix(vec3(dot(ALBEDO,vec3(0.3,0.6,0.1))),ALBEDO,0.72)*ink*vec3(0.92,0.96,0.88); BACKLIGHT = c.rgb*c.rgb*vec3(0.80,1.0,0.40)*through*1.1*ink; SPECULAR *= 0.55; }
	AO = occ; AO_LIGHT_AFFECT = 0.25;
}

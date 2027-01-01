shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, skip_vertex_transform;
// Trees too far off to need every branch: a picture of each one, turned to face you
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;
uniform vec2 grid = vec2(8.0,6.0);
uniform float scale = 1.0;
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform float land_size = 512.0;
uniform vec3 eye_at;
vec2 fold(vec2 u){ u = abs(u); return 1.0-abs(1.0-u); }
// how much sky a spot under the trees can see: the floor of thick woods is far darker than the sky above it
float shelter(vec3 w, float up){ vec2 c = textureLod(canopy, fold(w.xz/land_size+0.5), 0.0).rg; return (1.0-0.55*c.r*smoothstep(19.0,2.0,up))*(1.0-0.45*c.g*smoothstep(3.6,0.2,up)); }
varying vec3 wpos; varying float melt; varying float occ; varying float tone; varying vec3 nn;
varying float sunny;
#define LOOSE 1.0
#define GLINT 0.001
#include "res://shaders/sun.gdshaderinc"
void vertex(){
	vec3 o = MODEL_MATRIX[3].xyz; float wide = length(MODEL_MATRIX[0].xyz), tall = length(MODEL_MATRIX[1].xyz); vec4 q = INSTANCE_CUSTOM;   // cell, near, far, tone
	vec2 d = eye_at.xz-o.xz; float r = length(d); d /= max(r,0.001); vec2 side = vec2(d.y,-d.x); float near_ = q.y*scale, far_ = q.z*scale;
	float r2 = r+(fract(sin(dot(floor(o.xz*5.0),vec2(127.1,311.7)))*43758.5453)-0.5)*7.0; melt = (r2<near_||r>far_*mix(0.86,1.0,q.w)) ? 0.0 : 1.0;
	float c = q.x+floor(fract(q.w*37.0)*2.0); vec2 u = UV; if(fract(q.w*91.0)>0.5) u.x = 1.0-u.x; UV = (vec2(mod(c,grid.x),floor(c/grid.x))+u)/grid;
	vec3 p = o+vec3(side.x,0.0,side.y)*(VERTEX.x*wide)+vec3(0.0,VERTEX.y*tall,0.0); wpos = p; occ = shelter(p,VERTEX.y*tall); sunny = sun_through(p,VERTEX.y*tall,shade_from); tone = mix(0.80,1.15,q.w);
	NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(vec3(d.x,0.9,d.y)+vec3(side.x,0.0,side.y)*VERTEX.x*1.2)); VERTEX = (VIEW_MATRIX*vec4(p,1.0)).xyz; nn = NORMAL; if(melt<=0.0) VERTEX = vec3(0.0,0.0,1.0);
}
void fragment(){
	vec4 c = texture(tex,UV,-0.8);
	// seen through as much as the real crown would be: every speck shows or not by how much of it is needle
	float ppm = VIEWPORT_SIZE.y*0.87/max(length(VERTEX),1.0); vec3 q = floor(wpos*exp2(ceil(log2(ppm)+0.25))); float h = fract(sin(dot(q,vec3(12.9898,78.233,37.719)))*43758.5453);      // specks about a pixel across, fixed to the tree
	float solid = smoothstep(0.50,0.74,c.a); float a = max(solid, smoothstep(h*0.80-0.03,h*0.80+0.09,c.a))*0.98;
	float woody = smoothstep(-0.005,0.06,c.r-c.g); c.rgb = mix(c.rgb*vec3(1.10,1.12,1.0), mix(vec3(dot(c.rgb,vec3(0.33))),c.rgb,0.60)*0.44, woody);          // bark and bare twigs stand dark against the light
	NORMAL = normalize(nn+0.55*normalize(vec3(h-0.5,0.3,fract(h*37.0)-0.5)));          // the engine turns this round for a card seen from behind; the tree was already facing you
	ALBEDO = c.rgb*c.rgb*0.35*tone+c.rgb*0.62*tone; ALPHA = clamp(a,0.0,1.0); ALPHA_SCISSOR_THRESHOLD = 0.35; ALPHA_ANTIALIASING_EDGE = 0.6; ALPHA_TEXTURE_COORDINATE = UV*vec2(textureSize(tex,0));
	ROUGHNESS = 0.95; SPECULAR = 0.06; AO = occ; AO_LIGHT_AFFECT = 0.4; BACKLIGHT = c.rgb*c.rgb*0.35;
}

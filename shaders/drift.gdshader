shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// Leaves that have blown up against the foot of a tree and stayed there
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic; uniform sampler2D height : repeat_disable, filter_nearest; uniform sampler2D zone : repeat_disable, filter_linear; uniform sampler2D splat : repeat_disable, filter_linear; uniform sampler2D feel : repeat_disable, filter_linear;
uniform float cell = 2.0; uniform float land_size = 512.0; uniform float wet = 0.0; uniform vec3 eye_at; uniform float reach = 26.0; uniform sampler2D canopy : repeat_disable, filter_linear; varying float occ; varying vec3 col;
vec4 h4(vec2 p){ vec4 q = fract(vec4(p.xyxy)*vec4(0.1031,0.1030,0.0973,0.1099)); q += dot(q,q.wzxy+33.33); return fract((q.xxyz+q.yzzw)*q.zywx); }
float ground(vec2 p){
	vec2 g = clamp((p+0.5*land_size)/cell, vec2(0.0), vec2(float(textureSize(height,0).x)-1.001)); ivec2 i = ivec2(g); vec2 f = fract(g);
	float a = texelFetch(height,i,0).r, b = texelFetch(height,i+ivec2(1,0),0).r, c = texelFetch(height,i+ivec2(0,1),0).r, d = texelFetch(height,i+ivec2(1,1),0).r;
	return f.x+f.y < 1.0 ? a+(b-a)*f.x+(c-a)*f.y : d+(c-d)*(1.0-f.x)+(b-d)*(1.0-f.y);
}
// how high litter has piled against a trunk of radius r: more on some sides than others, nothing at the outer edge
float heap(vec2 off, float r, float sd){ float an = atan(off.x,off.y), l = length(off); float w = 0.62+0.24*sin(an*2.0+sd*6.28)+0.14*sin(an*5.0-sd*17.0)+0.12*sin(an*9.0+sd*40.0); float R = (r*2.7+0.34)*(0.82+0.22*sin(an*3.0+sd*9.0)*0.7+0.10*sin(an*7.0+sd*31.0)); float u = clamp((l-r*0.9)/max(R-r*0.9,0.01),0.0,1.0); w += 0.16*sin(an*23.0+sd*70.0)+0.10*sin(an*37.0-sd*51.0); return min(0.055+0.42*r,0.170)*w*pow(1.0-u,1.6); }
// COLOR.r numbers the leaf
varying float sunny;
#define LOOSE 0.52
#define GLINT 0.004
#include "res://shaders/sun.gdshaderinc"
void vertex(){
	vec3 o = (MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz; float r = INSTANCE_CUSTOM.r, sd = INSTANCE_CUSTOM.g; vec4 q = h4(vec2(COLOR.r*911.0+3.0,sd*733.0+7.0)), t = h4(vec2(COLOR.r*517.0+29.0,sd*389.0+41.0));
	float an = q.x*6.2831, out_ = pow(q.y,1.8); vec2 dir = vec2(sin(an),cos(an)); vec2 off = dir*(r*1.60+0.03+(r*1.3+0.30)*out_); vec2 p = o.xz+off; vec2 uv = p/land_size+0.5; vec4 zn = textureLod(zone,uv,0.0);
	float d = distance(o.xz,eye_at.xz); float keep = step(q.z,(1.0-0.35*zn.r)*(1.0-0.9*zn.g)*(1.0-smoothstep(0.02,0.06,textureLod(feel,uv,0.0).r*2.0))*(1.0-0.8*textureLod(splat,uv,0.0).b))*smoothstep(reach*0.62,reach*0.46,d); float size = 0.200*mix(0.55,1.15,t.x)*keep;
	vec3 v = VERTEX; float c1 = (t.y-0.3)*1.2; v.y += c1*v.x*v.x*4.0+(t.z-0.5)*v.z*v.z*5.0; float a2 = t.w*6.2831; v.xz = mat2(vec2(cos(a2),sin(a2)),vec2(-sin(a2),cos(a2)))*v.xz;
	vec3 n = normalize(vec3(-c1*v.x*4.0,1.0,-(t.z-0.5)*v.z*5.0)); float up = (1.0-out_)*(0.25+0.75*fract(q.w*7.0)); float ca = cos(up*1.15), sa = sin(up*1.15);      // the closest ones lean on the bark
	float along = dot(v.xz,dir); vec2 across = v.xz-dir*along; vec3 lean = vec3(across.x,0.0,across.y)+vec3(dir.x,0.0,dir.y)*(along*ca)+vec3(0.0,-along*sa,0.0); lean += vec3(0.0,v.y*ca,0.0)+vec3(dir.x,0.0,dir.y)*v.y*sa;
	n = normalize(vec3(n.x,n.y*ca,n.z)+vec3(dir.x,0.0,dir.y)*sa); vec3 w = vec3(p.x,ground(p)+heap(off,r,sd)+0.012+0.035*up,p.y)+lean*size;
	float id = floor(fract(t.x*31.7)*16.0); UV = (UV+vec2(mod(id,4.0),floor(id/4.0)))/4.0; col = vec3(mix(0.45,0.92,fract(q.w*13.0))); vec2 c = textureLod(canopy,abs(uv),0.0).rg; occ = (1.0-0.55*c.r)*(1.0-0.45*c.g);
	VERTEX = (VIEW_MATRIX*vec4(w,1.0)).xyz; sunny = sun_through(w,0.0,-VERTEX.z); NORMAL = normalize(mat3(VIEW_MATRIX)*n); if(size<0.001) VERTEX = vec3(0.0,0.0,1.0);
}
void fragment(){ vec4 c = texture(tex,UV); if(c.a<0.42) discard; ALBEDO = c.rgb*col*mix(1.0,0.5,wet); ROUGHNESS = mix(0.74,0.4,wet); SPECULAR = 0.25; BACKLIGHT = c.rgb*0.08; AO = occ*0.8*mix(1.0,0.58,night); AO_LIGHT_AFFECT = 0.3*(1.0-night); if(dot(NORMAL,VIEW)<0.0) NORMAL = -NORMAL; }

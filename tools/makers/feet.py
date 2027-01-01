# Built feet.gdshader (the mound of litter round a trunk) out of ground.gdshader so the two always match.
# Out of date: the sun and night lines were added to both shaders by hand later, and running this would take them out of drift.gdshader again
from where import GAME
S=GAME+'/shaders/'; g=open(S+'ground.gdshader',encoding='utf8').read()
a=g.index('void vertex(){'); b=g.index('// height-weighted mix')
MOUND='''uniform float reach = 26.0; varying float near_;
// ground height between the grid points, the same two triangles the ground itself is drawn with
float flat_(vec2 p){ vec2 q = (p+0.5*land_size)/cell; ivec2 i = ivec2(floor(q)); vec2 f = fract(q); float a = HG(i), b = HG(i+ivec2(1,0)), c = HG(i+ivec2(0,1)), d = HG(i+ivec2(1,1)); return f.x+f.y < 1.0 ? a+(b-a)*f.x+(c-a)*f.y : d+(c-d)*(1.0-f.x)+(b-d)*(1.0-f.y); }
// how high litter has piled against a trunk of radius r: more on some sides than others, nothing at the outer edge
float heap(vec2 off, float r, float sd){ float an = atan(off.x,off.y), l = length(off); float w = 0.62+0.24*sin(an*2.0+sd*6.28)+0.14*sin(an*5.0-sd*17.0)+0.12*sin(an*9.0+sd*40.0); float R = (r*2.7+0.34)*(0.82+0.22*sin(an*3.0+sd*9.0)*0.7+0.10*sin(an*7.0+sd*31.0)); float u = clamp((l-r*0.9)/max(R-r*0.9,0.01),0.0,1.0); w += 0.16*sin(an*23.0+sd*70.0)+0.10*sin(an*37.0-sd*51.0); return min(0.055+0.42*r,0.170)*w*pow(1.0-u,1.6); }
'''
V='''void vertex(){
	vec3 o = (MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz; float r = INSTANCE_CUSTOM.r, sd = INSTANCE_CUSTOM.g; float u = VERTEX.y; vec2 dir = VERTEX.xz; vec2 off = dir*mix(r*0.75,r*3.0+0.44,u);
	float show = smoothstep(reach,reach*0.68,distance(o.xz,eye_at.xz)); vec2 p = o.xz+off; const float e = 0.03;
	float h = flat_(p), m = heap(off,r,sd)*show; vec2 s = vec2(flat_(p+vec2(0.6,0.0))-flat_(p-vec2(0.6,0.0)), flat_(p+vec2(0.0,0.6))-flat_(p-vec2(0.0,0.6)))/1.2 + show*vec2(heap(off+vec2(e,0.0),r,sd)-heap(off-vec2(e,0.0),r,sd), heap(off+vec2(0.0,e),r,sd)-heap(off-vec2(0.0,e),r,sd))/(2.0*e);
	vec3 w = vec3(p.x,h+m-0.004-0.02*smoothstep(0.85,1.0,u)-0.05*(1.0-show),p.y); near_ = mix(1.0,smoothstep(-0.1,0.75,(length(off)-r*1.35)/(r*1.2+0.20)),show);
	VERTEX = (inverse(MODEL_MATRIX)*vec4(w,1.0)).xyz; NORMAL = normalize(vec3(-s.x,1.0,-s.y)); TANGENT = vec3(1.0,0.0,0.0); BINORMAL = vec3(0.0,0.0,1.0); wp = vec3(p.x,h,p.y); UV = p; occ = shelter(wp,0.0);
}
'''
out=g[:a]+MOUND.replace('HG(','hgt(')+V+g[b:]
k='AO_LIGHT_AFFECT = 0.30;'; assert out.count(k)==1
out=out.replace(k,k+' ALBEDO *= mix(vec3(0.60,0.57,0.55),vec3(1.0),near_); AO *= mix(0.55,1.0,near_);')
z_='smoothstep(0.06,0.94, z.r+'; assert out.count(z_)==1; out=out.replace(z_,'smoothstep(0.06,0.94, z.r*mix(0.50,1.0,near_)+')
open(S+'feet.gdshader','w',encoding='utf8',newline='\n').write(out)
c=open(S+'carpet.gdshader',encoding='utf8').read(); g0=c[c.index('float ground(vec2 p){'):c.index('void vertex(){')]
heap=MOUND[MOUND.index('// how high'):]
D='''shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// Leaves that have blown up against the foot of a tree and stayed there
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic; uniform sampler2D height : repeat_disable, filter_nearest; uniform sampler2D zone : repeat_disable, filter_linear; uniform sampler2D splat : repeat_disable, filter_linear; uniform sampler2D feel : repeat_disable, filter_linear;
uniform float cell = 2.0; uniform float land_size = 512.0; uniform float wet = 0.0; uniform vec3 eye_at; uniform float reach = 26.0; uniform sampler2D canopy : repeat_disable, filter_linear; varying float occ; varying vec3 col;
vec4 h4(vec2 p){ vec4 q = fract(vec4(p.xyxy)*vec4(0.1031,0.1030,0.0973,0.1099)); q += dot(q,q.wzxy+33.33); return fract((q.xxyz+q.yzzw)*q.zywx); }
'''+g0+heap+'''// COLOR.r numbers the leaf
void vertex(){
	vec3 o = (MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz; float r = INSTANCE_CUSTOM.r, sd = INSTANCE_CUSTOM.g; vec4 q = h4(vec2(COLOR.r*911.0+3.0,sd*733.0+7.0)), t = h4(vec2(COLOR.r*517.0+29.0,sd*389.0+41.0));
	float an = q.x*6.2831, out_ = pow(q.y,1.8); vec2 dir = vec2(sin(an),cos(an)); vec2 off = dir*(r*1.60+0.03+(r*1.3+0.30)*out_); vec2 p = o.xz+off; vec2 uv = p/land_size+0.5; vec4 zn = textureLod(zone,uv,0.0);
	float d = distance(o.xz,eye_at.xz); float keep = step(q.z,(1.0-0.35*zn.r)*(1.0-0.9*zn.g)*(1.0-smoothstep(0.02,0.06,textureLod(feel,uv,0.0).r*2.0))*(1.0-0.8*textureLod(splat,uv,0.0).b))*smoothstep(reach*0.62,reach*0.46,d); float size = 0.200*mix(0.55,1.15,t.x)*keep;
	vec3 v = VERTEX; float c1 = (t.y-0.3)*1.2; v.y += c1*v.x*v.x*4.0+(t.z-0.5)*v.z*v.z*5.0; float a2 = t.w*6.2831; v.xz = mat2(vec2(cos(a2),sin(a2)),vec2(-sin(a2),cos(a2)))*v.xz;
	vec3 n = normalize(vec3(-c1*v.x*4.0,1.0,-(t.z-0.5)*v.z*5.0)); float up = (1.0-out_)*(0.25+0.75*fract(q.w*7.0)); float ca = cos(up*1.15), sa = sin(up*1.15);      // the closest ones lean on the bark
	float along = dot(v.xz,dir); vec2 across = v.xz-dir*along; vec3 lean = vec3(across.x,0.0,across.y)+vec3(dir.x,0.0,dir.y)*(along*ca)+vec3(0.0,-along*sa,0.0); lean += vec3(0.0,v.y*ca,0.0)+vec3(dir.x,0.0,dir.y)*v.y*sa;
	n = normalize(vec3(n.x,n.y*ca,n.z)+vec3(dir.x,0.0,dir.y)*sa); vec3 w = vec3(p.x,ground(p)+heap(off,r,sd)+0.012+0.035*up,p.y)+lean*size;
	float id = floor(fract(t.x*31.7)*16.0); UV = (UV+vec2(mod(id,4.0),floor(id/4.0)))/4.0; col = vec3(mix(0.45,0.92,fract(q.w*13.0))); vec2 c = textureLod(canopy,abs(uv),0.0).rg; occ = (1.0-0.55*c.r)*(1.0-0.45*c.g);
	VERTEX = (VIEW_MATRIX*vec4(w,1.0)).xyz; NORMAL = normalize(mat3(VIEW_MATRIX)*n); if(size<0.001) VERTEX = vec3(0.0,0.0,1.0);
}
void fragment(){ vec4 c = texture(tex,UV); if(c.a<0.42) discard; ALBEDO = c.rgb*col*mix(1.0,0.5,wet); ROUGHNESS = mix(0.74,0.4,wet); SPECULAR = 0.25; BACKLIGHT = c.rgb*0.08; AO = occ*0.8; AO_LIGHT_AFFECT = 0.3; if(dot(NORMAL,VIEW)<0.0) NORMAL = -NORMAL; }
'''
open(S+'drift.gdshader','w',encoding='utf8',newline='\n').write(D)

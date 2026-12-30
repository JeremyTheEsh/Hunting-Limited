shader_type spatial;
render_mode cull_back;
uniform vec3 a : source_color = vec3(0.24,0.21,0.14);
uniform vec3 b : source_color = vec3(0.13,0.13,0.085);
uniform vec3 c : source_color = vec3(0.36,0.31,0.22);
uniform vec3 d : source_color = vec3(0.07,0.06,0.045);
uniform float scale = 26.0;
uniform float weave = 900.0;
uniform float rough = 0.95;
uniform float metal = 0.0;
uniform float spec = 0.2;
uniform float pattern = 1.0;
uniform float shade = 1.0;
varying vec3 p; varying vec3 n0;
float hash(vec3 q){ return fract(sin(dot(q, vec3(127.1,311.7,74.7)))*43758.5453); }
float vn(vec3 q){ vec3 i=floor(q), f=fract(q); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z); }
float fb(vec3 q){ return 0.55*vn(q)+0.3*vn(q*2.1+3.0)+0.15*vn(q*4.3+7.0); }
void vertex(){ p=VERTEX; n0=NORMAL; }
void fragment(){
	vec3 q=p*scale; float m1=fb(q), m2=fb(q*1.3+11.0), m3=fb(vec3(q.x*2.6,q.y*0.8,q.z*2.6)+23.0);
	vec3 col=mix(a,b,smoothstep(0.47,0.51,m1)); col=mix(col,c,smoothstep(0.56,0.59,m2)); col=mix(col,d,smoothstep(0.60,0.63,m3));
	col=mix(a,col,pattern);
	float w=0.5+0.5*sin(p.x*weave+p.y*weave*0.6)*sin(p.z*weave-p.y*weave*0.7); w=mix(1.0,w,smoothstep(0.9,0.15,length(fwidth(p))*weave*0.4));
	ALBEDO=shade*col*(0.80+0.28*w)*(0.86+0.28*vn(q*6.0)); ROUGHNESS=rough; METALLIC=metal; SPECULAR=spec;
}

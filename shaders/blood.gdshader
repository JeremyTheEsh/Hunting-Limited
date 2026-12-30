shader_type spatial;
render_mode cull_disabled, depth_draw_never;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 u=UV-0.5; float s=COLOR.a*50.0; float r=length(u)*2.0; float e=0.55+0.40*vn(u*6.0+s)-0.25*vn(u*17.0+s*3.0);
	float a=1.0-smoothstep(e-0.10,e,r); a=max(a,smoothstep(0.55,0.62,vn(u*13.0+s*2.0))*(1.0-smoothstep(0.6,1.0,r))*0.8);
	ALBEDO=COLOR.rgb; ALPHA=a*0.92; ROUGHNESS=0.5; SPECULAR=0.12;
}

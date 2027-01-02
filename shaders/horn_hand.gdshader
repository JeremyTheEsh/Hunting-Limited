shader_type spatial;
// A shed antler in your hand: brown and grooved low down, worn pale at the tips. COLOR = sky, how worn, how pearled, a fresh break; CUSTOM0 = centimetres from the burr
uniform float shade = 1.0; varying vec3 cm; varying vec4 mark;
float h3(vec3 p){ p = fract(p*0.1031); p += dot(p,p.zyx+31.32); return fract((p.x+p.y)*p.z); }
float vn(vec3 p){ vec3 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z); }
void vertex(){ cm = CUSTOM0.xyz; mark = COLOR; }
void fragment(){
	vec4 by = clamp(mark,0.0,1.0); float g = vn(cm*vec3(3.0,0.6,3.0)+vn(cm*0.6)*3.0), f = vn(cm*1.5)*0.6+vn(cm*4.0)*0.4, grain = vn(cm*18.0), bead = vn(cm*3.3);
	vec3 base = mix(vec3(0.085,0.048,0.024),vec3(0.265,0.170,0.095),smoothstep(0.25,0.85,g*0.6+f*0.6)); vec3 c = mix(base,vec3(0.235,0.185,0.125),smoothstep(0.18,0.86,by.g+0.16*(f-0.5)));
	c *= mix(1.0,mix(0.55,1.05,bead),by.b*0.7)*(0.86+0.28*grain)*mix(0.45,1.0,by.r); ALBEDO = clamp(c,0.0,0.26)*shade; ROUGHNESS = mix(0.80,0.62,by.g); SPECULAR = 0.15; AO = by.r;
}

shader_type canvas_item;
// the edges of your view close in as the light goes, with a trace of the grain you see in the dark
uniform float dark = 0.0;
float h(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
void fragment(){
	vec2 d = (UV-0.5)*vec2(1.12,1.0); float r = length(d)*1.36; float v = smoothstep(0.42,1.18,r)*mix(0.09,0.52,dark);
	float n = (h(floor(FRAGCOORD.xy*0.5)+fract(TIME)*71.0)-0.5)*mix(0.006,0.030,dark);
	COLOR = vec4(vec3(max(n,0.0)), clamp(v+abs(n),0.0,1.0)); 
}

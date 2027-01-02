shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// A reflector tack. Light sent at it comes straight back where it came from, so it shines only for whoever is holding the light, only inside
// the beam, and only from the side it faces. By day, or with the lamp off, it is a dull little button on the bark
uniform vec3 beam = vec3(0.0); uniform float reach = 120.0; varying float grow;
void vertex(){
	vec3 c = (MODELVIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz; float d = length(c); float px = d*0.0036/max(abs(PROJECTION_MATRIX[1][1])/1.73,1.0); float on = step(0.001,beam.r+beam.g+beam.b);
	vec3 out_ = normalize((MODELVIEW_MATRIX*vec4(0.0,0.0,1.0,0.0)).xyz); float side = smoothstep(0.12,0.55,dot(out_,-c/max(d,0.01)));
	float cone = smoothstep(0.80,0.95,-normalize(c).z); grow = clamp(side*cone*pow(clamp(1.0-d/reach,0.0,1.0),0.6)*smoothstep(0.3,2.5,d),0.0,1.0); VERTEX *= max(1.0, on*sqrt(grow)*px/0.0115);
}
void fragment(){ ALBEDO = vec3(0.17,0.16,0.14); ROUGHNESS = 0.35; SPECULAR = 0.5; EMISSION = beam*clamp(grow,0.0,1.0); }

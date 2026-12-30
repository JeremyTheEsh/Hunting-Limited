shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The little reflector in the back of a nock. Light sent at it comes straight back where it came from, so it only shines for
// whoever is holding the light: dull red plastic by day, a hard point of light in the beam of your headlamp
uniform vec3 beam = vec3(0.0); uniform float reach = 90.0; varying float far_; varying float grow;
void vertex(){
	vec3 c = (MODELVIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz; float d = length(c); float px = 2.0*d/(max(abs(PROJECTION_MATRIX[1][1]),0.1)*VIEWPORT_SIZE.y); float on = step(0.001,beam.r+beam.g+beam.b);
	float cone = smoothstep(0.80,0.97,-normalize(c).z); far_ = d; grow = cone*pow(clamp(1.0-d/reach,0.0,1.0),0.7)*smoothstep(0.8,4.5,d); VERTEX *= max(1.0, on*grow*1.7*px/0.0042);
}
void fragment(){ ALBEDO = vec3(0.24,0.030,0.020); ROUGHNESS = 0.25; SPECULAR = 0.6; float f = mix(0.40,1.0,abs(dot(normalize(NORMAL),normalize(VIEW)))); EMISSION = beam*(grow+0.02)*f; }

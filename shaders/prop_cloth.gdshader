shader_type spatial;
render_mode cull_disabled;
// printed camouflage or plain cloth with a real weave. CUSTOM0 = ao, -, seam or palm, -
uniform sampler2D print_t : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 plain : source_color = vec3(0.10,0.10,0.085);
uniform vec3 second : source_color = vec3(0.030,0.030,0.028);   // where the third channel is set: seams, palms
uniform float camo = 1.0;
uniform float camo_gain = 1.0;
uniform float scale = 2.4;
uniform float weave = 14.0;
uniform float bump = 0.8;
uniform float rough = 0.93;
uniform float baked = 1.0;
varying vec3 p; varying vec3 n0; varying vec4 k;
varying mat3 nmat;
void vertex(){ nmat = MODELVIEW_NORMAL_MATRIX; p = VERTEX; n0 = NORMAL; k = mix(vec4(1.0,0.0,0.0,0.0), CUSTOM0, baked); }
void fragment(){
	vec3 n = normalize(n0)*(FRONT_FACING ? 1.0 : -1.0); vec3 w = pow(abs(n), vec3(6.0)); w /= w.x+w.y+w.z;
	vec3 q = p*scale; vec3 c = plain;
	if (camo > 0.0) c = mix(plain, (texture(print_t, q.zy+0.13).rgb*w.x + texture(print_t, q.xz+0.57).rgb*w.y + texture(print_t, q.xy).rgb*w.z)*camo_gain, camo);
	vec3 v = p*weave; vec3 a = texture(weave_t, v.zy).rgb, b = texture(weave_t, v.xz).rgb, d = texture(weave_t, v.xy).rgb;
	vec3 na = a*2.0-1.0, nb = b*2.0-1.0, nd = d*2.0-1.0; float sh = a.b*w.x+b.b*w.y+d.b*w.z;
	n = normalize(n + bump*(vec3(0.0,na.y,na.x)*w.x + vec3(nb.x,0.0,nb.y)*w.y + vec3(nd.x,nd.y,0.0)*w.z));
	c = mix(c, second, clamp(k.b,0.0,1.0)); c *= 0.50+0.95*sh; c *= mix(0.52,1.0,k.r);
	NORMAL = normalize(nmat*n);
	float f = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0); c += c*f*0.55;             // loose fibres catch light at the edge
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.16; AO = k.r; AO_LIGHT_AFFECT = 0.3;
}

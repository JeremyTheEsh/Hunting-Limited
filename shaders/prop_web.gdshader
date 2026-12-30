shader_type spatial;
render_mode cull_back;
// webbing strap: u across, v along in widths
uniform sampler2D web_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 col : source_color = vec3(0.035,0.035,0.033);
uniform vec3 stripe : source_color = vec3(0.035,0.035,0.033);
uniform float fuzz = 0.35;
varying vec3 p; 
void vertex(){ p = VERTEX; }
void fragment(){
	vec2 uv = UV*vec2(1.0,1.0); vec3 t = texture(web_t, uv).rgb; vec2 n = (t.rg*2.0-1.0);
	vec3 dp1 = dFdx(VERTEX), dp2 = dFdy(VERTEX); vec2 d1 = dFdx(UV), d2 = dFdy(UV); vec3 N = normalize(NORMAL); vec3 a = cross(dp2,N), b = cross(N,dp1); vec3 T = a*d1.x+b*d2.x, B = a*d1.y+b*d2.y; float im = inversesqrt(max(max(dot(T,T),dot(B,B)),1e-20));
	NORMAL = normalize(N + (T*n.x + B*n.y)*im*0.9);
	float g = texture(wear_t, p.xy*3.1+p.z*2.7).b; vec3 c = mix(col, stripe, smoothstep(0.10,0.02,abs(abs(UV.x-0.5)-0.24)));
	c = mix(c, vec3(0.15,0.13,0.10), 0.30*smoothstep(0.45,0.9,g)*fuzz*2.0); ALBEDO = c*(0.35+0.95*t.b); ROUGHNESS = 0.86; SPECULAR = 0.25;
}

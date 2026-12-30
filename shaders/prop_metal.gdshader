shader_type spatial;
render_mode cull_back;
// painted or bare metal: scratches, chips along the edges, rust round the welds, dust in the corners. CUSTOM0 = ao, edge, weld/dirt, -
uniform sampler2D wear_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_t : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color = vec3(0.045,0.048,0.038);
uniform vec3 bare : source_color = vec3(0.42,0.41,0.40);
uniform vec3 rust_c : source_color = vec3(0.20,0.085,0.035);
uniform vec3 dust : source_color = vec3(0.20,0.165,0.12);
uniform float gloss = 0.46;          // roughness of the paint
uniform float bare_rough = 0.42;
uniform float bare_metal = 0.9;
uniform float wear = 0.6;
uniform float rust = 0.6;
uniform float dirty = 0.5;
uniform float grain = 0.30;
uniform float scale = 2.2;
uniform float baked = 1.0;
uniform float wet = 0.0;
varying vec3 p; varying vec3 n0; varying vec4 k; varying vec3 wn;
varying mat3 nmat;
void vertex(){ nmat = MODELVIEW_NORMAL_MATRIX; p = VERTEX; n0 = NORMAL; k = mix(vec4(1.0,0.0,0.0,0.0), CUSTOM0, baked); wn = mat3(MODEL_MATRIX)*NORMAL; }
void fragment(){
	vec3 n = normalize(n0), a = abs(n); vec3 dx = dFdx(p), dy = dFdy(p); vec2 u, gx, gy; vec3 T, B;
	if (a.x > a.y && a.x > a.z) { u = p.zy; gx = dx.zy; gy = dy.zy; T = vec3(0,0,1); B = vec3(0,1,0); }
	else if (a.y > a.z) { u = p.xz; gx = dx.xz; gy = dy.xz; T = vec3(1,0,0); B = vec3(0,0,1); }
	else { u = p.xy; gx = dx.xy; gy = dy.xy; T = vec3(1,0,0); B = vec3(0,1,0); }
	u += vec2(floor(p.y*1.7)*0.37, floor(p.x*2.3)*0.21);
	vec3 w1 = textureGrad(wear_t, u*scale, gx*scale, gy*scale).rgb, w2 = textureGrad(wear_t, u.yx*scale*3.7+0.31, gx.yx*scale*3.7, gy.yx*scale*3.7).rgb;
	float gs = 9.0; vec3 g = textureGrad(grain_t, u*gs, gx*gs, gy*gs).rgb;
	float fade = smoothstep(0.004, 0.0008, length(fwidth(p)));
	float edge = k.g*(0.35+0.9*w2.g);
	float chip = smoothstep(0.60, 0.74, edge*0.95*wear + w1.g*0.42*wear + w2.g*0.24*wear + 0.10*wear);
	float scr = clamp(w1.r*0.9 + w2.r*0.45, 0.0, 1.0)*wear;
	float bareb = clamp(max(chip, scr*0.55), 0.0, 1.0);
	float ru = smoothstep(0.50, 0.95, rust*(k.b*0.75 + chip*0.55*w1.b + w2.g*0.40 + (1.0-k.r)*0.25));
	vec3 c = paint*(0.80 + 0.45*w1.b)*(0.92+0.16*w2.b); c = mix(c, c*1.5+0.012, scr*0.35);
	float m = 0.0, r = clamp(gloss + (w1.b-0.5)*0.26 + (w2.b-0.5)*0.12, 0.12, 1.0);
	c = mix(c, bare*(0.65+0.5*w2.b), bareb); m = mix(m, bare_metal, bareb); r = mix(r, bare_rough+0.25*(w2.b-0.5), bareb);
	c = mix(c, rust_c*(0.45+1.1*w2.b)*(0.7+0.6*g.b), ru); m *= 1.0-ru; r = mix(r, 0.92, ru);
	float up = clamp(normalize(wn).y, 0.0, 1.0); float du = clamp(dirty*(up*0.42*smoothstep(0.35,0.8,w1.b) + (1.0-k.r)*0.55 + k.b*0.12), 0.0, 0.85);
	c = mix(c, dust*(0.6+0.6*w2.b), du); m *= 1.0-du; r = mix(r, 0.95, du);
	vec2 nn = (g.rg*2.0-1.0)*grain*fade*(1.0+1.5*ru);
	NORMAL = normalize(nmat*normalize(n + T*nn.x + B*nn.y));
	ALBEDO = c*mix(0.42,1.0,k.r)*mix(1.0,0.7,wet); METALLIC = m; ROUGHNESS = mix(r, r*0.45, wet); SPECULAR = 0.32; AO = k.r; AO_LIGHT_AFFECT = 0.25;
}

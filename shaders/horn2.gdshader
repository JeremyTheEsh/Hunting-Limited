shader_type spatial;
// Antler: stained dark down in the grooves and round the burr from rubbing trees, worn pale on the tips and the high spots
uniform sampler2D canopy : repeat_disable, filter_linear;
uniform float land_size = 512.0;
uniform vec3 tone = vec3(0.60, 0.46, 0.31);
uniform float dark : hint_range(0.0, 1.0) = 0.5;
vec2 fold(vec2 u){ u = abs(u); return 1.0-abs(1.0-u); }
// how much sky a spot under the trees can see: the floor of thick woods is far darker than the sky above it
float shelter(vec3 w, float up){ vec2 c = textureLod(canopy, fold(w.xz/land_size+0.5), 0.0).rg; return (1.0-0.55*c.r*smoothstep(19.0,2.0,up))*(1.0-0.45*c.g*smoothstep(3.6,0.2,up)); }
varying float occ; varying vec3 lp;
float hash2(vec2 p){ vec3 q = fract(vec3(p.xyx)*0.1031); q += dot(q, q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float lap(float i, float per){ return i-per*floor((i+0.5)/per); }      // mod() can land on per itself, which shows as a seam
// noise that meets itself round the back of the antler: x runs round it, `per` cells to a turn
float wn(vec2 p, float per){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); float a = lap(i.x, per), b = lap(i.x+1.0, per); return mix(mix(hash2(vec2(a,i.y)), hash2(vec2(b,i.y)), f.x), mix(hash2(vec2(a,i.y+1.0)), hash2(vec2(b,i.y+1.0)), f.x), f.y); }
// pearling: little round beads, no two alike. How tall the nearest one stands here, 0..1
float beads(vec2 p, float per, float many){ vec2 c = floor(p); float h = 0.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++){ vec2 k = c+vec2(float(i), float(j)), q = vec2(lap(k.x, per), k.y); float a = hash2(q+0.37), b = hash2(q*1.7+5.1), r = mix(0.30, 0.78, hash2(q.yx+9.7)); vec2 d = p-k-vec2(a, b); float s = max(0.0, 1.0-dot(d, d)/(r*r)); h = max(h, step(hash2(q*2.3+1.9), many)*r*s*s*(2.0-s)); }
	return h; }
void vertex(){ lp = VERTEX; occ = shelter((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz, 1.4); }
void fragment(){
	float along = COLOR.r, rough = COLOR.g, stain = COLOR.b, v = UV.y; float px = max(length(fwidth(lp)), fwidth(UV.x)*0.11);      // metres to a pixel here, worse where the surface turns away
	float bone = step(0.999, along)*step(0.999, rough);      // a fresh break
	// each kind of detail goes before it gets smaller than a pixel. The big knobs and dark channels hold on to 8 or 10 yards
	float fine = 1.0-smoothstep(0.0004, 0.0014, px), mid = 1.0-smoothstep(0.0015, 0.0055, px), big = 1.0-smoothstep(0.0035, 0.0110, px);
	float worn = (1.0-smoothstep(0.008, 0.050, UV2.x))*smoothstep(0.30, 0.90, along), keep = (1.0-0.8*worn)*(1.0-bone)*smoothstep(-0.001, 0.004, v);      // only the last inch or two is polished
	// long wandering channels where the blood ran under the velvet, and a fine grain between them
	float bend = (wn(vec2(UV.x*5.0, v*13.0), 5.0)-0.5)*1.5;
	float ca = abs(wn(vec2(UV.x*7.0+bend, v*6.0), 7.0)-0.5), cb = abs(wn(vec2(UV.x*15.0-bend, v*9.0+31.0), 15.0)-0.5);
	float wide = 1.0-smoothstep(0.02, 0.24, ca), thin = 1.0-smoothstep(0.0, 0.17, cb);
	float grain = wn(vec2(UV.x*46.0+bend*4.0, v*70.0+7.0), 46.0);
	float some = smoothstep(0.0, 0.30, rough), knob = 0.0, bead = 0.0;
	if (rough*keep > 0.02 && big > 0.0){ knob = beads(vec2(UV.x*12.0+bend*0.4, v*118.0), 12.0, clamp(rough*0.60, 0.0, 0.5))*some;
		if (mid > 0.0) bead = beads(vec2(UV.x*21.0+bend*0.5, v*230.0+9.0), 21.0, clamp(rough*0.95, 0.0, 0.80))*some; }
	float blot = wn(vec2(UV.x*3.0, v*26.0+3.0), 3.0);
	float hgt = (-wide*0.0010*big-thin*0.0005*mid+grain*0.00030*fine)*keep+knob*0.0021*big+bead*0.0015*mid;
	// bend the normal by the slope of all that
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx); float det = dot(dx, r1);
	vec3 g = sign(det)*(dFdx(hgt)*r1+dFdy(hgt)*r2); g *= 0.85/max(abs(det), 1e-12); NORMAL = normalize(NORMAL-g*min(1.0, 1.1/max(length(g), 1e-4)));      // no slope steeper than a real bump
	float d = 0.10+stain*(0.26+0.44*dark)+(blot-0.5)*0.42;
	d += ((wide-0.30)*0.62*big+(thin-0.28)*0.34*mid)*keep*(0.45+0.75*stain)+(0.5-grain)*0.42*fine*keep;
	d += rough*keep*(0.04+(0.15-knob*0.85)*big+(0.15-bead*0.80)*mid); d = clamp(d*(1.0-0.6*worn), 0.0, 1.0);      // dirt sits between the beads, their tops are rubbed
	vec3 ivory = vec3(0.80, 0.70, 0.53), deep = tone*vec3(0.42, 0.35, 0.29);
	vec3 c = mix(tone, deep, d*(0.72+0.22*dark)); c = mix(c, tone*1.08+0.02, rough*keep*clamp(max(knob*big, bead*0.8*mid), 0.0, 0.6)*0.75); c = mix(c, ivory, worn*(0.72-0.25*dark)); c = mix(c, vec3(0.80, 0.70, 0.55)*(0.85+0.2*grain), bone);
	if (v < -0.002) c = mix(tone, vec3(0.34, 0.26, 0.19), 0.85)*0.8;      // the pedicle is skin and hair
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2))*0.80;
	ROUGHNESS = clamp(mix(0.84, 0.58, worn)+0.08*d, 0.0, 1.0); SPECULAR = 0.20; AO = occ; AO_LIGHT_AFFECT = 0.2; }

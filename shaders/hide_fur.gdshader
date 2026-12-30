shader_type spatial;
render_mode cull_back, depth_draw_opaque;
#include "res://shaders/hide.gdshaderinc"
// one thin layer of the outer coat, a little farther out than the last. Only the hairs that stand that high are drawn, so his outline is hair and not a hard edge
uniform float lay = 0.5;
void vertex(){
	part = floor(COLOR.r*8.0+0.5); fold_ao = pow(COLOR.g,1.45); ln = COLOR.b*2.0; rp = CUSTOM0.xyz; blotch = blotches(rp); occ = shelter((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz, VERTEX.y);
	VERTEX += (NORMAL*0.55+CUSTOM1.xyz*(0.35+0.75*lay))*ln*0.0185*lay;
}
void fragment(){
	if(bitten()) discard;
	float px = length(fwidth(rp)); if(ln<0.02 || px>0.0085) discard; vec3 h = texture(hair,UV).rgb; float keep_ = 1.0-smoothstep(0.0040,0.0085,px);
	if(max(h.g,h.r*0.72)*mix(0.86,1.06,h.b) < 0.24+lay*0.62+(1.0-keep_)*0.35) discard;
	vec4 m = texture(mark,UV); if(m.a>0.4) discard; vec3 c = coat_of(h,m);
	float shade = mix(fold_ao,1.0,0.55*m.r)*(0.80+0.34*lay); ALBEDO = c*shade; EMISSION = c*shade*fill*mix(0.26,1.0,occ*occ)*mix(0.10,0.42,smoothstep(-0.6,0.9,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y)); AO = occ; AO_LIGHT_AFFECT = 0.25; ROUGHNESS = 0.72; SPECULAR = 0.08; BACKLIGHT = c*0.22;
}
